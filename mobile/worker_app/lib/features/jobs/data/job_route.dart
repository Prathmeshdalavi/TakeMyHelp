import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/location/location_service.dart';
import '../../../core/maps/maps_config.dart';
import '../../../core/network/backend.dart';
import '../domain/job.dart';
import 'location_sharing.dart';
import 'work_store.dart';

typedef RoutePoint = ({double latitude, double longitude});

/// A way by road as the server gave it. [traffic] when [seconds] counts the
/// traffic of that moment.
class JobRoute {
  JobRoute({
    required this.points,
    required this.meters,
    required this.seconds,
    required this.traffic,
  }) : _along = _measure(points);

  static JobRoute? fromJson(Object? json) => switch (json) {
    {
      'polyline': final String line,
      'distanceMeters': final num meters,
      'durationSeconds': final num seconds,
      'traffic': final bool traffic,
    }
        when line.isNotEmpty =>
      JobRoute(
        points: decodePolyline(line),
        meters: meters.toDouble(),
        seconds: seconds.toDouble(),
        traffic: traffic,
      ),
    _ => null,
  };

  final List<RoutePoint> points;
  final double meters;
  final double seconds;
  final bool traffic;

  /// How far along the line each point is.
  final List<double> _along;

  static List<double> _measure(List<RoutePoint> points) {
    var sum = 0.0;
    return [
      for (var i = 0; i < points.length; i++)
        i == 0 ? 0 : sum += _apart(points[i - 1], points[i]),
    ];
  }

  /// The place on the road nearest to [from]. Where the road passes the same
  /// spot twice, the one nearest to [last] along it is meant.
  OnRoad locate(RoutePoint from, {double last = 0}) {
    final total = _along.last;
    if (points.length < 2 || total == 0) {
      return (away: _apart(from, points.first), done: 0, ahead: points);
    }
    final places = <({double away, double along, int next, RoutePoint at})>[];
    var nearest = double.infinity;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final (ax, ay) = _metres(from, a);
      final (bx, by) = _metres(from, b);
      final dx = bx - ax;
      final dy = by - ay;
      final square = dx * dx + dy * dy;
      final t = square == 0
          ? 0.0
          : (-(ax * dx + ay * dy) / square).clamp(0.0, 1.0);
      final away = math.sqrt(
        math.pow(ax + dx * t, 2) + math.pow(ay + dy * t, 2),
      );
      nearest = math.min(nearest, away);
      places.add((
        away: away,
        along: _along[i - 1] + (_along[i] - _along[i - 1]) * t,
        next: i,
        at: (
          latitude: a.latitude + (b.latitude - a.latitude) * t,
          longitude: a.longitude + (b.longitude - a.longitude) * t,
        ),
      ));
    }
    final here = places
        .where((p) => p.away <= nearest + 15)
        .reduce(
          (x, y) => (x.along - last).abs() <= (y.along - last).abs() ? x : y,
        );
    return (
      away: here.away,
      done: here.along / total,
      ahead: [
        here.at,
        ...points.skip(here.next).skipWhile((p) => p == here.at),
      ],
    );
  }

  double get lineLength => _along.last;
}

/// [away] is metres from the road, [done] the share of it that is behind, and
/// [ahead] the rest of the line.
typedef OnRoad = ({double away, double done, List<RoutePoint> ahead});

/// Why the trip cannot be shown in full.
enum TripProblem { searching, unavailable, failed, noGps, weakGps }

/// The trip to the customer as it stands now.
@immutable
class JobTrip {
  const JobTrip({
    this.ahead = const [],
    this.metersLeft,
    this.secondsLeft,
    this.progress = 0,
    this.traffic = false,
    this.problem,
  });

  /// The road still to travel. Empty while none is known: a straight line would
  /// be wrong.
  final List<RoutePoint> ahead;
  final double? metersLeft;
  final double? secondsLeft;

  /// 0 to 1, over every road taken on this trip.
  final double progress;

  /// Whether the time counts live traffic.
  final bool traffic;
  final TripProblem? problem;

  /// Null unless it holds for where the worker is now.
  int? get minutes => switch (secondsLeft) {
    final s? when problem == null => math.max(1, (s / 60).round()),
    _ => null,
  };

  /// Whether the phone does not know well enough where it is, so that no time
  /// is known at all.
  bool get lost =>
      problem == TripProblem.noGps || problem == TripProblem.weakGps;
}

// Every answer from Google is paid for, so one is asked for only when it would
// change something, and never more often than these allow. The server has its
// own limit.
/// The waits grow while no new road was ever reached: someone in a building far
/// from the road is always beside it.
const _afterLeavingRoad = [
  Duration(seconds: 20),
  Duration(seconds: 60),
  Duration(minutes: 3),
];

/// A drifting position has not left the road. This far from where the last road
/// was asked for, besides what both positions may be wrong by, is a real move.
const _reallyMoved = 75.0;
const _afterMoving = Duration(seconds: 90);
const _movedFar = 1000.0;
const _forTraffic = Duration(minutes: 3);
const _afterFailure = Duration(seconds: 60);
const _whileUnavailable = Duration(minutes: 5);

/// No position for this long means the signal is lost: one comes every 15 s.
const _gpsLost = Duration(seconds: 45);

/// A road this old says nothing about the traffic now.
const _trafficOld = Duration(minutes: 7);

/// Follows the worker along the road to the job under way. Null when there is
/// no trip to show.
class JobTripStore extends Notifier<JobTrip?> {
  JobRoute? _route;
  double _along = 0;

  /// Metres travelled on roads that have been replaced since.
  double _before = 0;
  MyPlace? _askedFrom;

  /// The last position exact enough to place on the road.
  MyPlace? _exact;
  DateTime? _askedWhen;
  DateTime? _routeWhen;
  DateTime? _since;
  TripProblem? _problem;
  int _offRoad = 0;

  /// Roads asked for because the last one was left, without reaching any.
  int _leftRoads = 0;
  bool _busy = false;

  /// Whether a screen shows this. Nobody pays for a map that is not looked at.
  bool _seen = true;

  @override
  JobTrip? build() {
    _route = null;
    _along = 0;
    _before = 0;
    _askedFrom = null;
    _exact = null;
    _askedWhen = null;
    _routeWhen = null;
    _problem = TripProblem.searching;
    _offRoad = 0;
    _leftRoads = 0;
    _busy = false;
    final job = ref.watch(
      workProvider.select(
        (w) => w.stage == JobStage.onTheWay && w.active?.home != null
            ? w.active!.id
            : null,
      ),
    );
    final backend = ref.watch(backendProvider);
    if (job == null || backend == null || !ref.watch(mapsEnabledProvider)) {
      return null;
    }
    _since = _now;
    ref
      ..onCancel(() => _seen = false)
      ..onResume(() {
        _seen = true;
        // What it showed last may be old by now.
        Future.microtask(() {
          if (ref.mounted) _step(backend, job);
        });
      })
      ..listen(myPositionProvider, (_, at) => _step(backend, job, moved: true));
    // Notices a lost signal and new traffic while nothing moves.
    final clock = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _step(backend, job),
    );
    ref.onDispose(clock.cancel);
    Future.microtask(() {
      if (ref.mounted) _step(backend, job, moved: true);
    });
    return const JobTrip(problem: TripProblem.searching);
  }

  DateTime get _now => ref.read(nowProvider)();

  bool get _onScreen => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
    _ => true,
  };

  void _step(Backend backend, String job, {bool moved = false}) {
    if (!_seen) return;
    final at = ref.read(myPositionProvider);
    if (at == null || _now.difference(at.when) > _gpsLost) {
      _show(
        _exact,
        _now.difference(at?.when ?? _since!) > _gpsLost
            ? TripProblem.noGps
            : TripProblem.searching,
      );
      return;
    }
    if (at.fix.accuracy > worstAccuracyMetres) {
      // The server does not take this position either, so a road asked for now
      // would start from an older one.
      _show(_exact, TripProblem.weakGps);
      return;
    }
    _exact = at;
    if (moved) _notice(at);
    _show(at, _route == null ? _problem : null);
    if (_onScreen && _wanted(at)) unawaited(_ask(backend, job, at));
  }

  /// Counts positions in a row that are off the road, so that one bad reading
  /// does not cost a new route. Standing still is not leaving it either.
  void _notice(MyPlace at) {
    final route = _route;
    final from = _askedFrom;
    if (route == null || from == null) return;
    final away = route.locate(_point(at.fix), last: _along).away;
    if (away <= math.max(60, at.fix.accuracy * 2)) {
      _offRoad = 0;
      _leftRoads = 0;
    } else if (_apart(_point(from.fix), _point(at.fix)) >=
        _reallyMoved + from.fix.accuracy + at.fix.accuracy) {
      _offRoad++;
    } else {
      _offRoad = 0;
    }
  }

  bool _wanted(MyPlace at) {
    final when = _askedWhen;
    if (_busy) return false;
    if (when == null) return true;
    final since = _now.difference(when);
    if (_problem == TripProblem.unavailable) return since >= _whileUnavailable;
    if (_problem != null) return since >= _afterFailure;
    if (since >= _forTraffic) return true;
    if (_offRoad >= 2) {
      return since >=
          _afterLeavingRoad[math.min(_leftRoads, _afterLeavingRoad.length - 1)];
    }
    return since >= _afterMoving &&
        _apart(_point(_askedFrom!.fix), _point(at.fix)) >= _movedFar;
  }

  Future<void> _ask(Backend backend, String job, MyPlace at) async {
    _busy = true;
    _askedFrom = at;
    _askedWhen = _now;
    if (_offRoad >= 2) _leftRoads++;
    bool stale() => !ref.mounted || _askedFrom != at;
    try {
      final json = await backend.get('/experts/me/jobs/$job/route');
      if (stale()) return;
      final route = json is Map ? JobRoute.fromJson(json['route']) : null;
      if (route != null) {
        if (_route case final old?) {
          _before += old.lineLength == 0
              ? 0
              : old.meters * _along / old.lineLength;
        }
        _route = route;
        _routeWhen = _now;
        _along = 0;
        _offRoad = 0;
        _problem = null;
      } else {
        _problem = json is Map && json['available'] == false
            ? TripProblem.unavailable
            : TripProblem.failed;
      }
    } on AppException {
      // The road known so far stays.
      if (stale()) return;
      _problem = TripProblem.failed;
    } finally {
      if (!stale()) {
        _busy = false;
        _step(backend, job);
      }
    }
  }

  void _show(MyPlace? at, TripProblem? problem) {
    final route = _route;
    if (route == null) {
      state = JobTrip(problem: problem);
      return;
    }
    if (at == null) {
      state = JobTrip(ahead: route.points, problem: problem);
      return;
    }
    final here = route.locate(_point(at.fix), last: _along);
    _along = here.done * route.lineLength;
    final left = route.meters * (1 - here.done);
    final behind = _before + route.meters * here.done;
    state = JobTrip(
      ahead: here.ahead,
      metersLeft: left,
      secondsLeft: route.seconds * (1 - here.done),
      progress: behind + left == 0 ? 1 : behind / (behind + left),
      traffic: route.traffic && _now.difference(_routeWhen!) < _trafficOld,
      problem: problem,
    );
  }
}

final jobTripProvider = NotifierProvider<JobTripStore, JobTrip?>(
  JobTripStore.new,
);

RoutePoint _point(GeoFix at) =>
    (latitude: at.latitude, longitude: at.longitude);

/// Metres east and north of [from]. Flat, which is exact enough within a city.
(double, double) _metres(RoutePoint from, RoutePoint to) => (
  (to.longitude - from.longitude) *
      111320 *
      math.cos(from.latitude * math.pi / 180),
  (to.latitude - from.latitude) * 110574,
);

double _apart(RoutePoint a, RoutePoint b) {
  final (x, y) = _metres(a, b);
  return math.sqrt(x * x + y * y);
}

/// Google's encoded polyline format.
List<RoutePoint> decodePolyline(String line) {
  final points = <RoutePoint>[];
  var at = 0, latitude = 0, longitude = 0;
  int next() {
    var shift = 0, value = 0, chunk = 0x20;
    while (chunk >= 0x20 && at < line.length) {
      chunk = line.codeUnitAt(at++) - 63;
      value |= (chunk & 0x1f) << shift;
      shift += 5;
    }
    return value.isOdd ? ~(value >> 1) : value >> 1;
  }

  while (at < line.length) {
    latitude += next();
    longitude += next();
    points.add((latitude: latitude / 1e5, longitude: longitude / 1e5));
  }
  return points;
}
