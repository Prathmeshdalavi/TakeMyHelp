import 'package:customer_app/app/router/app_router.dart';
import 'package:customer_app/app/router/routes.dart';
import 'package:customer_app/core/config/remote_config.dart';
import 'package:customer_app/core/network/backend.dart';
import 'package:customer_app/features/tracking/tracking_page.dart';
import 'package:customer_app/shared/widgets/premium.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../server_double.dart';
import 'tracking_page_test.dart' show backendOver, wait;

Map<String, Object?> _booking(String status) => {
  'id': 'b1',
  'code': 'TMH1',
  'status': status,
  'draft': {
    'serviceTitle': 'Cleaning',
    'start': '2026-12-29T10:00:00Z',
    'minutes': 60,
    'price': 199,
    'originalPrice': 199,
    'instant': true,
  },
  'address': {'label': 'Home'},
  'createdAt': '2026-12-29T09:00:00Z',
  'expert': status == 'CONFIRMED' ? null : {'id': 'e1', 'name': 'Asha Rao'},
};

void main() {
  /// The real booking page, on what the server says about the booking.
  Future<void> show(WidgetTester tester, String status, bool on) async {
    tester.view.physicalSize = const Size(720, 1640);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final server = FakeServer({
      'GET /bookings': (200, [_booking(status)]),
      'GET /bookings/b1': (200, _booking(status)),
      'GET /app/config': (200, <String, Object?>{}),
    });
    final router = buildRouter(initialLocation: Routes.bookingDetail('b1'));
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          backendProvider.overrideWithValue(backendOver(server)),
          trackingEnabledProvider.overrideWithValue(on),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await wait(tester, 2);
  }

  final entry = find.widgetWithText(PrimaryButton, 'Track your expert');

  testWidgets('sits under the expert, on screen, and opens the map page', (
    tester,
  ) async {
    await show(tester, 'ASSIGNED', true);
    expect(entry.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(entry).dy,
      greaterThan(tester.getBottomLeft(find.text('Asha Rao')).dy),
    );
    await tester.tap(entry);
    await wait(tester, 1);
    expect(find.byType(TrackingPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('offered only on the way, and only when switched on', (
    tester,
  ) async {
    await show(tester, 'ASSIGNED', false);
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(entry, findsNothing);
    for (final status in ['CONFIRMED', 'ARRIVED', 'IN_PROGRESS']) {
      await show(tester, status, true);
      expect(entry, findsNothing, reason: status);
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('a build without Maps never offers it', () async {
    final c = ProviderContainer(
      overrides: [
        remoteConfigProvider.overrideWith(
          (_) => const RemoteConfig(featureFlags: 'live-tracking=on'),
        ),
      ],
    );
    addTearDown(c.dispose);
    await c.read(remoteConfigProvider.future);
    expect(c.read(trackingEnabledProvider), isFalse);
  });
}
