import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:takemyhelp_tracking/takemyhelp_tracking.dart';

import '../../core/errors/app_exception.dart';

/// Polls the server for one booking while the app is on screen.
///
/// The server decides whether the helper may be seen and sends a position only
/// then. No route or arrival time is sent.
class BookingTrackingSource implements TrackingSource {
  BookingTrackingSource(
    this._fetch, {
    this.interval = const Duration(seconds: 10),
  }) {
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _hidden = true;
        _next?.cancel();
      },
      onShow: () {
        _hidden = false;
        unawaited(_poll());
      },
    );
  }

  /// The app's own authenticated GET of this booking's tracking.
  final Future<Object?> Function() _fetch;
  final Duration interval;

  late final AppLifecycleListener _lifecycle;
  StreamController<TrackingUpdate>? _out;
  StreamController<TrackingUpdate>? _asking;
  Timer? _next;

  /// Running while the server has asked for fewer requests. Nothing, not even
  /// coming back to the app, asks before it ends.
  Timer? _held;
  int _misses = 0;
  bool _hidden = false;

  @override
  Stream<TrackingUpdate> watch() {
    _end();
    final out = StreamController<TrackingUpdate>();
    out.onListen = () => unawaited(_poll());
    out.onCancel = () {
      if (identical(_out, out)) _next?.cancel();
    };
    _out = out;
    return out.stream;
  }

  @override
  Future<void> retry() async {}

  @override
  void dispose() {
    _lifecycle.dispose();
    _held?.cancel();
    _end();
  }

  void _end() {
    _next?.cancel();
    unawaited(_out?.close());
    _out = null;
  }

  /// [first], doubled for each failure in a row, but no more than [most].
  Duration _backOff(Duration first, Duration most) {
    final wait = first * pow(2, min(_misses++, 6)).toInt();
    return wait > most ? most : wait;
  }

  Future<void> _poll() async {
    _next?.cancel();
    final out = _out;
    // One request at a time for each stream.
    if (out == null || !out.hasListener || _hidden) return;
    if ((_held?.isActive ?? false) || identical(_asking, out)) return;
    _asking = out;
    Duration? wait = interval;
    var limited = false;
    try {
      final data = await _fetch();
      if (!identical(_out, out) || out.isClosed) return;
      final snapshot = snapshotFrom(data! as Map<String, dynamic>);
      _misses = 0;
      out.add(TrackingUpdate(TrackingConnection.live, snapshot));
      if (snapshot.stage == TrackingStage.completed ||
          snapshot.stage == TrackingStage.cancelled) {
        wait = null;
      }
    } catch (error) {
      if (!identical(_out, out) || out.isClosed) return;
      // A lost link or a busy server is not a failure: say so and ask later.
      switch (error is AppException ? error.code : null) {
        case 'NETWORK_ERROR':
          out.add(const TrackingUpdate(TrackingConnection.offline));
          wait = _backOff(interval, const Duration(minutes: 1));
        case 'INTERNAL_ERROR':
          out.add(const TrackingUpdate(TrackingConnection.reconnecting));
          wait = _backOff(interval, const Duration(minutes: 1));
        case 'RATE_LIMITED':
          out.add(const TrackingUpdate(TrackingConnection.reconnecting));
          wait = _backOff(
            const Duration(seconds: 30),
            const Duration(minutes: 5),
          );
          limited = true;
        default:
          wait = null;
          out.addError(error);
      }
    } finally {
      if (identical(_asking, out)) _asking = null;
    }
    if (wait == null || !identical(_out, out)) return;
    if (limited) {
      _held = Timer(wait, () => unawaited(_poll()));
    } else if (!_hidden) {
      _next = Timer(wait, () => unawaited(_poll()));
    }
  }
}

/// Reads one answer of `GET /bookings/{id}/tracking`. A position is used only
/// while the server says the helper is sharing. [now] is for tests.
TrackingSnapshot snapshotFrom(Map<String, dynamic> json, {DateTime? now}) {
  double number(Object? value) => (value! as num).toDouble();
  final home = json['home'] as Map<String, dynamic>;
  final helper = json['helper'] as Map<String, dynamic>;
  final sharing = json['sharing'] == true;
  final at = sharing ? json['position'] as Map<String, dynamic>? : null;
  return TrackingSnapshot(
    assignmentId: json['assignmentId'] as String,
    stage: switch (json['status']) {
      'ASSIGNED' => TrackingStage.assigned,
      'ARRIVED' || 'IN_PROGRESS' => TrackingStage.arrived,
      'COMPLETED' => TrackingStage.completed,
      'CANCELLED' => TrackingStage.cancelled,
      final other => throw FormatException('Not trackable: $other'),
    },
    home: LatLng(number(home['latitude']), number(home['longitude'])),
    addressLabel: json['addressLabel'] as String?,
    helper: HelperSummary(
      firstName: helper['firstName'] as String,
      rating: (helper['rating'] as num?)?.toDouble(),
      serviceName: helper['serviceName'] as String?,
    ),
    helperSharing: sharing,
    // The server sends an age, so a wrong clock on this phone does not matter.
    fix: at == null
        ? null
        : HelperFix(
            position: LatLng(number(at['latitude']), number(at['longitude'])),
            recordedAt: (now ?? DateTime.now()).subtract(
              Duration(seconds: (at['ageSeconds'] as num).round()),
            ),
          ),
  );
}
