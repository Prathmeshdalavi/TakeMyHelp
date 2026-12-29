import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:worker_app/core/network/backend.dart';
import 'package:worker_app/features/auth/data/session.dart';
import 'package:worker_app/features/jobs/data/customer_sharing.dart';
import 'package:worker_app/features/jobs/presentation/customer_sharing_card.dart';

import 'live_support.dart';
import 'server_double.dart';

const _path = '/experts/me/location-sharing';

Map<String, Object?> _says({
  bool given = false,
  bool visible = false,
  String version = customerSharingVersion,
}) => {
  'available': true,
  'version': version,
  'given': given,
  'visibleNow': visible,
};

void main() {
  Future<FakeServer> open(
    WidgetTester tester,
    Map<String, Object?> says, {
    String flags = 'live-tracking=on',
  }) async {
    final server = FakeServer({
      'GET /app/config': (200, {'featureFlags': flags}),
      'GET $_path': (200, says),
      'PUT $_path': (200, _says(given: true)),
      'DELETE $_path': (200, _says()),
    });
    final c = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(
          Backend(
            Dio(BaseOptions(baseUrl: 'http://server'))
              ..httpClientAdapter = server,
            MemoryTokens(),
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.read(sessionProvider.notifier).apply({'phone': '9876543210'});
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(home: Scaffold(body: CustomerSharingCard())),
      ),
    );
    await tester.pumpAndSettle();
    return server;
  }

  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('nothing is shown or asked while the feature is off', (
    tester,
  ) async {
    for (final flags in ['', 'live-tracking=off', 'chat=on']) {
      final server = await open(tester, _says(), flags: flags);
      expect(find.byType(Switch), findsNothing);
      expect(server.calls, isNot(contains('GET $_path')));
      await close(tester);
    }
  });

  testWidgets('it is off until the worker reads the terms and agrees', (
    tester,
  ) async {
    final server = await open(tester, _says());
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(customerSharingTerms), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(server.calls, isNot(contains('PUT $_path')));
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agree'));
    await tester.pumpAndSettle();
    expect(server.bodies['PUT $_path'], {'version': customerSharingVersion});
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    await close(tester);
  });

  testWidgets('being seen is said, and turned off in one tap', (tester) async {
    final server = await open(tester, _says(given: true));
    expect(find.text('Your customer can see your location'), findsNothing);

    server.answers['GET $_path'] = (200, _says(given: true, visible: true));
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text('Your customer can see your location'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(server.calls.last, 'DELETE $_path');
    expect(find.text('Off. No customer can see you.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a withdrawal that did not reach the server is not claimed', (
    tester,
  ) async {
    final server = await open(tester, _says(given: true, visible: true));
    server.answers['DELETE $_path'] = (0, null);
    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('Your customer can see your location'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await close(tester);
  });

  testWidgets('words this app does not have cannot be agreed to', (
    tester,
  ) async {
    await open(tester, _says(version: 'newer'));
    expect(find.byType(Switch), findsNothing);
    await close(tester);
  });
}
