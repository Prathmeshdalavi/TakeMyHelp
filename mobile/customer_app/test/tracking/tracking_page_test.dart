import 'package:customer_app/app/router/app_router.dart';
import 'package:customer_app/app/router/routes.dart';
import 'package:customer_app/core/network/backend.dart';
import 'package:customer_app/features/booking/presentation/booking_detail_screen.dart';
import 'package:customer_app/features/tracking/tracking_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../live_support.dart';
import '../server_double.dart';
import 'tracking_answers.dart';

Backend backendOver(FakeServer server) => Backend(
  Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = server,
  MemoryTokens(),
);

Future<void> wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.pump(const Duration(milliseconds: 10));
}

void main() {
  testWidgets('the route shows no tracking while it is switched off', (
    tester,
  ) async {
    final router = buildRouter(initialLocation: Routes.bookingTracking('b1'));
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await wait(tester, 1);
    expect(find.text("Tracking isn't available"), findsOneWidget);
  });

  testWidgets('switched on without a server, it does not crash', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [trackingEnabledProvider.overrideWithValue(true)],
        child: const MaterialApp(home: TrackingPage(bookingId: 'b1')),
      ),
    );
    expect(find.text("Tracking isn't available"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switched on, it asks the booking for its status', (
    tester,
  ) async {
    final server = FakeServer({
      'GET /bookings/b1/tracking': (200, {...answer(), 'sharing': true}),
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendProvider.overrideWithValue(backendOver(server)),
          trackingEnabledProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          home: TrackingPage(
            bookingId: 'b1',
            mapBuilder: (_, _, _) => const SizedBox.expand(),
          ),
        ),
      ),
    );
    await wait(tester, 2);
    expect(server.calls, ['GET /bookings/b1/tracking']);
    expect(find.text('Asha is assigned'), findsOneWidget);

    // The helper stops sharing.
    server.answers['GET /bookings/b1/tracking'] = (200, answer());
    await wait(tester, 11);
    expect(find.text("We can't see Asha's location"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('booking details stops polling under another page', (
    tester,
  ) async {
    final server = FakeServer({
      'GET /bookings/b1': (404, {'code': 'NOT_FOUND', 'message': 'no'}),
    });
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendProvider.overrideWithValue(backendOver(server))],
        child: MaterialApp(
          navigatorKey: navigator,
          home: const BookingDetailScreen(bookingId: 'b1'),
        ),
      ),
    );
    await wait(tester, 11);
    var calls = server.calls.length;
    expect(calls, greaterThanOrEqualTo(2));

    // A dialog leaves the screen in view, so it keeps asking.
    showDialog<void>(
      context: navigator.currentContext!,
      builder: (_) => const AlertDialog(),
    );
    await wait(tester, 11);
    expect(server.calls.length, greaterThan(calls));
    navigator.currentState!.pop();
    await wait(tester, 1);

    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await wait(tester, 2);
    calls = server.calls.length;
    await wait(tester, 40);
    expect(server.calls.length, calls);

    navigator.currentState!.pop();
    await wait(tester, 12);
    expect(server.calls.length, greaterThan(calls));
    await tester.pumpWidget(const SizedBox());
  });
}
