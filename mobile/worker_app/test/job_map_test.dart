import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:worker_app/core/maps/maps_config.dart';
import 'package:worker_app/core/network/backend.dart';
import 'package:worker_app/features/jobs/data/job_route.dart';
import 'package:worker_app/features/jobs/data/location_sharing.dart';
import 'package:worker_app/features/jobs/data/work_store.dart';
import 'package:worker_app/features/jobs/domain/job.dart';
import 'package:worker_app/features/jobs/presentation/job_map.dart';

import 'live_support.dart';
import 'server_double.dart';

/// The road goes 2 km north, then east to the home.
const _json = {
  'id': 'j1',
  'area': 'Vashi',
  'stage': 'onTheWay',
  'latitude': 19.018,
  'longitude': 73.019,
};
const _asks = 'GET /experts/me/jobs/j1/route';

String _encode(List<(double, double)> points) {
  final out = StringBuffer();
  void put(int value) {
    var v = value < 0 ? ~(value << 1) : value << 1;
    while (v >= 0x20) {
      out.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    out.writeCharCode(v + 63);
  }

  var lat = 0, lng = 0;
  for (final (a, b) in points) {
    final (x, y) = ((a * 1e5).round(), (b * 1e5).round());
    put(x - lat);
    put(y - lng);
    (lat, lng) = (x, y);
  }
  return out.toString();
}

final _road = _encode([(19, 73), (19.018, 73), (19.018, 73.019)]);

(int, Object?) _answer({
  bool traffic = true,
  num seconds = 600,
  String? line,
}) => (
  200,
  {
    'available': true,
    'route': {
      'polyline': line ?? _road,
      'distanceMeters': 4000,
      'durationSeconds': seconds,
      'traffic': traffic,
    },
  },
);

class _Work extends WorkNotifier {
  @override
  WorkState build() =>
      WorkState(online: true, active: Job.fromJson(_json), stage: .onTheWay);
}

void main() {
  GoogleMap? shown;
  late DateTime now;

  Future<ProviderContainer> show(
    WidgetTester tester, {
    Map<String, Object?> job = _json,
    bool maps = true,
    FakeServer? server,
  }) async {
    shown = null;
    now = DateTime(2026, 12, 29, 10);
    tester.view.physicalSize = const Size(720, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          nowProvider.overrideWithValue(() => now),
          mapsEnabledProvider.overrideWithValue(maps),
          if (server != null) ...[
            backendProvider.overrideWithValue(
              Backend(
                Dio(BaseOptions(baseUrl: 'http://server'))
                  ..httpClientAdapter = server,
                MemoryTokens(),
              ),
            ),
            workProvider.overrideWith(_Work.new),
          ],
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                JobMap(
                  job: Job.fromJson(job),
                  surface: (map) {
                    shown = map;
                    return const SizedBox.expand();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return ProviderScope.containerOf(tester.element(find.byType(JobMap)));
  }

  /// Time passes, on the clock and for the timers.
  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i += 5) {
      now = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
    }
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> move(
    WidgetTester tester,
    ProviderContainer c,
    double latitude,
    double longitude, {
    double accuracy = 5,
  }) async {
    c.read(myPositionProvider.notifier).set((
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  /// Stays at a place for a while, with a position every 15 seconds.
  Future<void> stay(
    WidgetTester tester,
    ProviderContainer c,
    double latitude,
    double longitude,
    int seconds,
  ) async {
    for (var i = 0; i < seconds; i += 15) {
      await wait(tester, 15);
      await move(tester, c, latitude, longitude);
    }
  }

  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  int asked(FakeServer server) => server.calls.where((c) => c == _asks).length;

  List<LatLng> way() => [
    for (final p in shown!.polylines)
      if (p.polylineId.value == 'way') ...p.points,
  ];

  test('reads Google’s encoded lines', () {
    // Google's own example.
    expect(decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@'), [
      (latitude: 38.5, longitude: -120.2),
      (latitude: 40.7, longitude: -120.95),
      (latitude: 43.252, longitude: -126.453),
    ]);
    expect(decodePolyline(''), isEmpty);
  });

  test('where a road passes twice, it keeps to the part it was on', () {
    // North 1 km and back again.
    final route = JobRoute(
      points: decodePolyline(_encode([(19, 73), (19.009, 73), (19, 73)])),
      meters: 2000,
      seconds: 200,
      traffic: true,
    );
    const at = (latitude: 19.003, longitude: 73.0);
    expect(route.locate(at).done, closeTo(1 / 6, 0.01));
    expect(
      route.locate(at, last: route.lineLength * 0.8).done,
      closeTo(5 / 6, 0.01),
    );
  });

  testWidgets('shows the road, arrival, distance and progress', (tester) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await tester.pump();
    expect(find.text('Finding the fastest road…'), findsOneWidget);

    // A little beside the road: the marker stays where the phone is, and the
    // line keeps to the road.
    await move(tester, c, 19, 73.0002);
    expect(way(), hasLength(3));
    expect(way().first.longitude, closeTo(73, 1e-6));
    expect(way().last, const LatLng(19.018, 73.019));
    final maid = shown!.markers.singleWhere((m) => m.markerId.value == 'me');
    expect(maid.position, const LatLng(19, 73.0002));
    final home = shown!.markers.singleWhere((m) => m.markerId.value == 'home');
    expect(home.position, const LatLng(19.018, 73.019));
    expect(find.text('Arriving 10:10 AM'), findsOneWidget);
    expect(find.text('10 min · 4.0 km left · Live traffic'), findsOneWidget);

    // At the corner about half is done, and the first leg is gone.
    await move(tester, c, 19.018, 73);
    expect(way(), hasLength(2));
    expect(find.text('5 min · 2.0 km left · Live traffic'), findsOneWidget);
    expect(c.read(jobTripProvider)!.progress, closeTo(0.5, 0.01));
    expect(asked(server), 1);
    await close(tester);
  });

  testWidgets('asks again for new traffic, not at every position', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    await stay(tester, c, 19, 73, 165);
    expect(asked(server), 1);
    server.answers[_asks] = _answer(seconds: 1200, traffic: false);
    await stay(tester, c, 19, 73, 30);
    expect(asked(server), 2);
    expect(find.text('20 min · 4.0 km left · Without traffic'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a long way along the road asks after 90 seconds', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    await stay(tester, c, 19.012, 73, 75);
    expect(asked(server), 1);
    await stay(tester, c, 19.012, 73, 30);
    expect(asked(server), 2);
    await close(tester);
  });

  testWidgets(
    'leaving the road works out a new one, one bad reading does not',
    (tester) async {
      final server = FakeServer({_asks: _answer()});
      final c = await show(tester, server: server);
      await move(tester, c, 19.009, 73);
      // 1 km of 4 is done.
      expect(c.read(jobTripProvider)!.progress, closeTo(0.25, 0.01));
      await wait(tester, 30);

      // About 105 m off, once; then back; then rough readings far away.
      await move(tester, c, 19.009, 73.001);
      await move(tester, c, 19.009, 73);
      await move(tester, c, 19.009, 73.01, accuracy: 80);
      // Not even one very far away.
      await move(tester, c, 19.009, 73.01);
      await move(tester, c, 19.009, 73);
      expect(asked(server), 1);

      server.answers[_asks] = _answer(
        line: _encode([(19.009, 73.001), (19.009, 73.019), (19.018, 73.019)]),
      );
      await stay(tester, c, 19.009, 73.001, 30);
      expect(asked(server), 2);
      expect(way().first, const LatLng(19.009, 73.001));
      // What was travelled before still counts: 1 km done, 4 to go.
      expect(c.read(jobTripProvider)!.progress, closeTo(0.2, 0.01));
      await close(tester);
    },
  );

  testWidgets('a drifting position does not leave the road', (tester) async {
    // Asked for from a bad reading 50 m aside, so the road starts there and
    // the right place is 70 m off it.
    final server = FakeServer({
      _asks: _answer(line: _encode([(19, 73.0005), (19.018, 73.0005)])),
    });
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73.0003);
    await stay(tester, c, 19, 72.9998, 150);
    expect(asked(server), 1);
    await close(tester);
  });

  testWidgets('far from every road it is not asked again and again', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    // A building 200 m beside the road, while standing still.
    await move(tester, c, 19.009, 72.998);
    await stay(tester, c, 19.009, 72.998, 165);
    expect(asked(server), 1);

    // Then about on the grounds, 100 m to and fro, never reaching a road:
    // after 20 s, 60 s and then only with the traffic, every 3 minutes.
    for (var i = 0; i < 20; i++) {
      await stay(tester, c, i.isEven ? 19.010 : 19.009, 72.998, 30);
    }
    expect(asked(server), lessThanOrEqualTo(6));
    await close(tester);
  });

  testWidgets('leaving one road after another is noticed at once each time', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19.009, 73);
    for (var i = 1; i <= 3; i++) {
      final lng = 73 + i * 0.002;
      server.answers[_asks] = _answer(
        line: _encode([(19.009, lng), (19.018, lng), (19.018, 73.019)]),
      );
      await stay(tester, c, 19.009, lng, 30);
      expect(asked(server), 1 + i);
      await stay(tester, c, 19.0095, lng, 15);
    }
    await close(tester);
  });

  testWidgets('a weak signal shows no time until an exact position comes', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    expect(c.read(jobTripProvider)!.minutes, 10);

    // Rough, and on the far side of the corner: nothing of it is believed.
    await wait(tester, 15);
    await move(tester, c, 19.018, 73, accuracy: 68);
    expect(find.text('GPS signal is weak'), findsOneWidget);
    expect(find.text('Last known: 4.0 km left'), findsOneWidget);
    expect(find.textContaining('Arriving'), findsNothing);
    expect(find.textContaining(' min'), findsNothing);
    expect(c.read(jobTripProvider)!.minutes, isNull);
    expect(way(), hasLength(3));
    for (var i = 0; i < 16; i++) {
      await wait(tester, 15);
      await move(tester, c, 19.018, 73, accuracy: 68);
    }
    expect(asked(server), 1);

    await move(tester, c, 19.018, 73);
    expect(find.textContaining('Arriving'), findsOneWidget);
    expect(find.text('GPS signal is weak'), findsNothing);
    expect(asked(server), 2);
    await close(tester);
  });

  testWidgets('a weak signal from the start says so', (tester) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73, accuracy: 68);
    expect(find.text('Waiting for your exact location'), findsOneWidget);
    expect(asked(server), 0);
    await close(tester);
  });

  testWidgets('without a road it says so and draws no straight line', (
    tester,
  ) async {
    final server = FakeServer({_asks: (0, null)});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    expect(find.text('No road route right now'), findsOneWidget);
    expect(shown!.polylines, isEmpty);
    expect(shown!.markers, hasLength(2));

    server.answers[_asks] = _answer();
    await stay(tester, c, 19, 73, 45);
    expect(asked(server), 1);
    await stay(tester, c, 19, 73, 30);
    expect(way(), isNotEmpty);

    // A later failure keeps the road.
    server.answers[_asks] = (429, {'code': 'RATE_LIMITED', 'message': 'slow'});
    await stay(tester, c, 19, 73, 200);
    expect(asked(server), 3);
    expect(way(), isNotEmpty);
    expect(find.textContaining('Arriving'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a server without a key is asked only every five minutes', (
    tester,
  ) async {
    final server = FakeServer({
      _asks: (200, {'available': false, 'route': null}),
    });
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    await stay(tester, c, 19, 73, 280);
    expect(asked(server), 1);
    await stay(tester, c, 19, 73, 30);
    expect(asked(server), 2);
    await close(tester);
  });

  testWidgets('a lost signal is said, asks nothing, and recovers', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    await wait(tester, 300);
    expect(find.text('GPS signal lost'), findsOneWidget);
    expect(find.text('Last known: 4.0 km left'), findsOneWidget);
    expect(find.textContaining('Arriving'), findsNothing);
    expect(way(), isNotEmpty);
    expect(asked(server), 1);

    await move(tester, c, 19.001, 73);
    expect(find.textContaining('Arriving'), findsOneWidget);
    expect(asked(server), 2);
    await close(tester);
  });

  testWidgets('nothing is asked with the app off screen', (tester) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await stay(tester, c, 19, 73, 400);
    expect(asked(server), 1);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await wait(tester, 5);
    expect(asked(server), 2);
    await close(tester);
  });

  testWidgets('opens over the whole screen, where it can be moved', (
    tester,
  ) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, server: server);
    await move(tester, c, 19, 73);
    expect(shown!.scrollGesturesEnabled, isFalse);
    await tester.tap(find.byTooltip('Open the map'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(shown!.scrollGesturesEnabled, isTrue);
    expect(find.text('Arriving 10:10 AM'), findsOneWidget);
    // It keeps following there.
    await move(tester, c, 19.018, 73);
    expect(find.textContaining('5 min'), findsOneWidget);
    await tester.tap(find.byTooltip('Close the map'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Open the map'), findsOneWidget);
    await close(tester);
  });

  testWidgets('stays a picture without maps or without a home', (tester) async {
    final server = FakeServer({_asks: _answer()});
    final c = await show(tester, maps: false, server: server);
    await move(tester, c, 19, 73);
    expect(shown, isNull);
    expect(asked(server), 0);
    await show(tester, job: {'id': 'j1', 'area': 'Vashi'});
    expect(shown, isNull);
    await close(tester);
  });
}
