import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/location/location_consent.dart';
import '../../../core/location/location_service.dart';
import '../../../core/network/backend.dart';
import '../../auth/data/session.dart';
import 'customer_sharing.dart';
import 'work_store.dart';

/// The server ignores a fix wider than this.
const worstAccuracyMetres = 50;

/// How many ticks pass between checks that the server still has the expert
/// online: once a minute.
const _ticksPerStatusCheck = 4;

/// The background stream has died without saying so when this many ticks in a
/// row the phone gave a good position only because it was asked.
const _ticksWithoutStream = 4;

/// [on] while the location is being shared. [problem] is what is stopping it or
/// limiting it, in words the expert can act on. [stalled] while no usable
/// position can reach the server, which then offers no work.
typedef Sharing = ({bool on, String? problem, bool stalled});

const Sharing _idle = (on: false, problem: null, stalled: false);

/// The time, which tests replace.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// A position and when it was read: an old one means the signal is lost.
typedef MyPlace = ({GeoFix fix, DateTime when});

/// Where this phone last was while its position was being shared, for the map
/// on the job screen. Null while offline.
class MyPosition extends Notifier<MyPlace?> {
  @override
  MyPlace? build() => null;

  void set(GeoFix? fix) =>
      state = fix == null ? null : (fix: fix, when: ref.read(nowProvider)());
}

final myPositionProvider = NotifierProvider<MyPosition, MyPlace?>(
  MyPosition.new,
);

/// Tells the server where the expert is, only while they are online and signed
/// in. Sharing starts with the app on screen and then carries on with it
/// minimised or the phone locked.
///
/// It listens rather than watches: with the app off screen no frames are drawn,
/// and a rebuild could wait for one. Going offline must stop it at once.
class LocationSharing extends Notifier<Sharing> {
  Timer? _timer;
  StreamSubscription<GeoFix>? _positions;

  /// Whether the stream has ended while the app still listens. Android drops it
  /// for good when location is switched off, and does not bring it back.
  bool _broken = false;
  int _silent = 0;

  /// The newest position from the stream that has not been sent.
  GeoFix? _latest;

  /// Changes whenever sharing stops, so that late answers are dropped.
  int _run = 0;
  int? _busyRun;
  int _ticks = 0;

  /// Ask once each time they go online, so a "no" is not asked again and again.
  bool _ask = true;

  /// Why the app took the expert offline, shown until they go online again.
  String? _notice;

  @override
  Sharing build() {
    ref.watch(backendProvider);
    ref.watch(locationSourceProvider);
    ref.listen(sessionProvider.select((s) => s.signedIn), (_, _) => _update());
    ref.listen(workProvider.select((s) => s.online), (_, _) => _update());
    // The notification says who sees the position, so it is put up again when
    // that changes. Only on screen: a service cannot be started off it.
    ref.listen(customerSharingProvider.select((s) => s.value?.given ?? false), (
      _,
      _,
    ) {
      if (_onScreen) _stopPositions();
    });
    final lifecycle = AppLifecycleListener(
      onShow: _update,
      // Without the background stream nothing runs off screen.
      onHide: () {
        if (_positions == null) _halt();
      },
      onDetach: _halt,
    );
    ref.onDispose(() {
      lifecycle.dispose();
      _halt();
    });
    // After build returns, since this sets the state.
    Future.microtask(() {
      if (ref.mounted) _update();
    });
    return _idle;
  }

  bool get _wanted =>
      ref.read(backendProvider) != null &&
      ref.read(sessionProvider).signedIn &&
      ref.read(workProvider).online;

  bool get _onScreen => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
    _ => true,
  };

  void _update() {
    if (!_wanted) {
      _halt();
      _ask = true;
      ref.read(myPositionProvider.notifier).set(null);
      if (!ref.read(sessionProvider).signedIn) _notice = null;
      state = (on: false, problem: _notice, stalled: false);
      return;
    }
    _notice = null;
    // A background location service may only be started from the screen.
    if (!_onScreen) return;
    if (_timer != null) {
      // Back on screen, where a stream may be started again.
      if (_positions == null || _broken) unawaited(_tick(_run));
      return;
    }
    final run = _run;
    _ticks = 0;
    _timer = Timer.periodic(locationEvery, (_) => _tick(run));
    _tick(run);
  }

  void _halt() {
    _run++;
    _timer?.cancel();
    _timer = null;
    _stopPositions();
  }

  void _stopPositions() {
    _positions?.cancel();
    _positions = null;
    _latest = null;
    _broken = false;
    _silent = 0;
  }

  Future<void> _tick(int run) async {
    if (_busyRun == run) return;
    _busyRun = run;
    bool stale() => run != _run || !ref.mounted || !_wanted;
    try {
      final backend = ref.read(backendProvider)!;
      final source = ref.read(locationSourceProvider);

      // The server can take an expert offline without the app doing anything.
      if (++_ticks % _ticksPerStatusCheck == 0) {
        final me = await backend.get('/experts/me');
        if (stale()) return;
        if (me is Map && me['online'] == false) {
          ref.read(workProvider.notifier).serverWentOffline();
          return;
        }
      }

      final phone = ref.read(sessionProvider).phone!;
      if (!await ref.read(locationConsentProvider).given(phone)) {
        if (stale()) return;
        state = (
          on: false,
          problem: 'Location sharing is off. Go offline and online again.',
          stalled: true,
        );
        return;
      }
      if (stale()) return;

      final asking = _ask;
      _ask = false;
      await source.access(ask: asking);
      if (stale()) return;

      var limit = state.problem;
      // Location is on and allowed here. Off screen the broken stream is kept:
      // it holds the service that lets the timer go on reading the position,
      // and Android does not let that start again from there.
      if (_broken && _onScreen) _stopPositions();
      if (_positions == null) {
        final visible = await source.canShowBackgroundSharing(ask: asking);
        if (stale()) return;
        limit = visible
            ? null
            : 'Allow notifications to get jobs while your phone is locked.';
        if (visible && _onScreen) {
          final seen = ref.read(customerSharingProvider).value?.given ?? false;
          _positions = source
              .positions(customerMaySee: seen)
              .listen(
                (fix) {
                  _latest = fix;
                  _broken = false;
                  _silent = 0;
                },
                // The timer reads the position itself, says what is wrong and
                // starts the stream again.
                onError: (Object _) => _broken = true,
                onDone: () => _broken = true,
              );
        }
      }
      state = (on: true, problem: limit, stalled: state.stalled);

      final streamed = _latest;
      final at = streamed ?? await source.current();
      _latest = null;
      if (stale()) return;
      final rough = at.accuracy > worstAccuracyMetres;
      if (streamed == null && !rough && ++_silent >= _ticksWithoutStream) {
        _broken = true;
      }
      state = (
        on: true,
        problem: rough
            ? 'Your location is not exact enough for job requests.'
            : _positions == null
            ? limit
            : null,
        stalled: rough || !_valid(at),
      );
      if (!_valid(at)) return;
      try {
        await backend.put('/experts/me/location', {
          'latitude': at.latitude,
          'longitude': at.longitude,
          'accuracyMeters': at.accuracy,
        });
      } finally {
        // After the server has it, since the road is worked out from there. The
        // map moves without the server too.
        if (!stale()) ref.read(myPositionProvider.notifier).set(at);
      }
    } on AppException catch (e) {
      if (stale()) return;
      // A failed request is left to the next tick; being offline has its own
      // strip.
      if (e.code == locationDenied) {
        _stopPositions();
        state = (on: false, problem: e.message, stalled: true);
        await _leaveDuty(e.message);
      } else if (e.code == locationUnavailable) {
        state = (on: _positions != null, problem: e.message, stalled: true);
      }
    } finally {
      if (_busyRun == run) _busyRun = null;
    }
  }

  /// Without permission no work can reach them, so they are not left looking
  /// available. A visit already under way is not interrupted. If the server
  /// cannot be told now, the next tick tries again; either way it offers
  /// nothing to someone whose position is old.
  Future<void> _leaveDuty(String why) async {
    if (ref.read(workProvider).active != null) return;
    _notice = '$why You are now offline.';
    try {
      await ref.read(workProvider.notifier).setOnline(false);
    } catch (_) {
      _notice = null;
    }
  }

  /// Exactly 0,0 is a phone that does not know where it is.
  static bool _valid(GeoFix at) =>
      at.latitude.isFinite &&
      at.longitude.isFinite &&
      at.latitude.abs() <= 90 &&
      at.longitude.abs() <= 180 &&
      !(at.latitude == 0 && at.longitude == 0);
}

final locationSharingProvider = NotifierProvider<LocationSharing, Sharing>(
  LocationSharing.new,
);
