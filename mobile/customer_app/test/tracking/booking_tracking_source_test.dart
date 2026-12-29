import 'package:customer_app/core/network/backend.dart';
import 'package:customer_app/features/tracking/booking_tracking_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takemyhelp_tracking/takemyhelp_tracking.dart';

import '../live_support.dart';
import '../server_double.dart';
import 'tracking_answers.dart';

void main() {
  final now = DateTime(2026, 12, 29, 12);
  final position = {'latitude': 19.04, 'longitude': 73.03, 'ageSeconds': 20};

  test('a shared position is shown, dated by this phone', () {
    final snapshot = snapshotFrom({
      ...answer(),
      'sharing': true,
      'position': position,
    }, now: now);
    expect(snapshot.helperSharing, isTrue);
    expect(snapshot.fix!.position, const LatLng(19.04, 73.03));
    expect(snapshot.fix!.recordedAt, now.subtract(const Duration(seconds: 20)));
    expect(snapshot.route, isNull);
    expect(snapshot.stage, TrackingStage.assigned);
  });

  test('a position is dropped when the helper is not sharing', () {
    final snapshot = snapshotFrom({...answer(), 'position': position});
    expect(snapshot.helperSharing, isFalse);
    expect(snapshot.fix, isNull);
  });

  /// A source over the app's real [Backend], with a stand-in server.
  (BookingTrackingSource, FakeServer) start(Object? data) {
    final server = FakeServer({'GET /t': (200, data)});
    final dio = Dio(BaseOptions(baseUrl: 'http://server'))
      ..httpClientAdapter = server;
    final backend = Backend(dio, MemoryTokens());
    final source = BookingTrackingSource(() => backend.get('/t'));
    return (source, server);
  }

  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 10));
  }

  void move(WidgetTester tester, AppLifecycleState state) =>
      tester.binding.handleAppLifecycleStateChanged(state);

  void hide(WidgetTester tester) {
    move(tester, AppLifecycleState.inactive);
    move(tester, AppLifecycleState.hidden);
  }

  void show(WidgetTester tester) {
    move(tester, AppLifecycleState.inactive);
    move(tester, AppLifecycleState.resumed);
  }

  testWidgets('a busy server is asked less and less often', (tester) async {
    final (source, server) = start(answer());
    server.answers['GET /t'] = (429, {'code': 'RATE_LIMITED', 'message': 'no'});
    final seen = <TrackingConnection>[];
    final errors = <Object>[];
    source.watch().listen((u) => seen.add(u.connection), onError: errors.add);
    await wait(tester, 1);
    expect(server.calls.length, 1);
    expect(seen.last, TrackingConnection.reconnecting);

    // Coming back to the app does not cut the wait short.
    hide(tester);
    show(tester);
    await wait(tester, 28);
    expect(server.calls.length, 1);
    await wait(tester, 3);
    expect(server.calls.length, 2);
    await wait(tester, 55);
    expect(server.calls.length, 2);
    await wait(tester, 10);
    expect(server.calls.length, 3);
    expect(errors, isEmpty);

    server.answers['GET /t'] = (200, answer());
    await wait(tester, 125);
    final calls = server.calls.length;
    expect(seen.last, TrackingConnection.live);
    await wait(tester, 11);
    expect(server.calls.length, calls + 1);
    source.dispose();
  });

  testWidgets('pauses off screen and stops when the visit ends', (
    tester,
  ) async {
    final (source, server) = start(answer());
    final seen = <TrackingConnection>[];
    source.watch().listen((u) => seen.add(u.connection));
    await wait(tester, 1);
    server.answers['GET /t'] = (0, null);
    await wait(tester, 11);
    expect(seen.last, TrackingConnection.offline);

    hide(tester);
    final calls = server.calls.length;
    await wait(tester, 90);
    expect(server.calls.length, calls);
    server.answers['GET /t'] = (200, answer(status: 'COMPLETED'));
    show(tester);
    await wait(tester, 1);
    expect(server.calls.length, calls + 1);
    await wait(tester, 90);
    expect(server.calls.length, calls + 1);
    source.dispose();
  });

  testWidgets('a refusal is a failure, and a new watch tries again', (
    tester,
  ) async {
    final (source, server) = start(answer());
    server.answers['GET /t'] = (404, {'code': 'NOT_FOUND', 'message': 'no'});
    final errors = <Object>[];
    source.watch().listen((_) {}, onError: errors.add);
    await wait(tester, 30);
    expect((server.calls.length, errors.length), (1, 1));
    await source.retry();
    source.watch().listen((_) {}, onError: errors.add);
    await wait(tester, 1);
    expect((server.calls.length, errors.length), (2, 2));
    source.dispose();
  });
}
