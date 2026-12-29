import 'package:customer_app/core/config/remote_config.dart';
import 'package:customer_app/features/booking/domain/booking.dart';
import 'package:customer_app/features/booking/presentation/visit_actions.dart';
import 'package:customer_app/features/tracking/tracking_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Booking _booking(String status) => Booking.fromJson({
  'id': 'b1',
  'code': 'TMH1',
  'status': status,
  'draft': {
    'serviceTitle': 'Cleaning',
    'start': '2026-12-29T10:00:00Z',
    'minutes': 60,
    'price': 199,
    'originalPrice': 199,
  },
  'address': {'label': 'Home'},
  'createdAt': '2026-12-29T09:00:00Z',
  'expert': {'id': 'e1', 'name': 'Asha Rao'},
});

void main() {
  Future<void> show(WidgetTester tester, Booking booking, bool on) =>
      tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            trackingEnabledProvider.overrideWithValue(on),
            remoteConfigProvider.overrideWith((_) => const RemoteConfig()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) =>
                    ListView(children: visitActionRows(context, booking)),
              ),
            ),
          ),
        ),
      );

  testWidgets('offered only on the way, and only when switched on', (
    tester,
  ) async {
    final entry = find.text('Track your expert');
    await show(tester, _booking('ASSIGNED'), true);
    expect(entry, findsOneWidget);
    await show(tester, _booking('ASSIGNED'), false);
    expect(entry, findsNothing);
    for (final status in ['CONFIRMED', 'ARRIVED', 'IN_PROGRESS', 'COMPLETED']) {
      await show(tester, _booking(status), true);
      expect(entry, findsNothing, reason: status);
    }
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
