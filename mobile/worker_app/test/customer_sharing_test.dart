import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:worker_app/core/network/backend.dart';
import 'package:worker_app/features/auth/data/session.dart';
import 'package:worker_app/features/jobs/data/customer_sharing.dart';
import 'package:worker_app/features/jobs/presentation/customer_sharing_terms.dart';

import 'live_support.dart';
import 'server_double.dart';

const _path = '/experts/me/location-sharing';

Map<String, Object?> _says({
  bool given = false,
  String version = customerSharingVersion,
}) => {'available': true, 'version': version, 'given': given};

void main() {
  bool? mayGoOnline;

  Future<FakeServer> goOnline(
    WidgetTester tester,
    Map<String, Object?> says, {
    String flags = 'live-tracking=on',
  }) async {
    mayGoOnline = null;
    final server = FakeServer({
      'GET /app/config': (200, {'featureFlags': flags}),
      'GET $_path': (200, says),
      'PUT $_path': (200, _says(given: true)),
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
        key: UniqueKey(),
        container: c,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async =>
                    mayGoOnline = await agreeToBeSeen(context, ref),
                child: const Text('go online'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go online'));
    await tester.pumpAndSettle();
    return server;
  }

  final terms = find.text(customerSharingTerms);

  testWidgets('nothing is asked while the feature is off', (tester) async {
    for (final flags in ['', 'live-tracking=off', 'chat=on']) {
      final server = await goOnline(tester, _says(), flags: flags);
      expect(terms, findsNothing);
      expect(mayGoOnline, isTrue);
      expect(server.calls, isNot(contains('GET $_path')));
    }
  });

  testWidgets('without agreeing they do not go online', (tester) async {
    final server = await goOnline(tester, _says());
    expect(terms, findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(mayGoOnline, isFalse);
    expect(server.calls, isNot(contains('PUT $_path')));
  });

  testWidgets('agreeing is recorded and asked only once', (tester) async {
    final server = await goOnline(tester, _says());
    await tester.tap(find.text('Agree'));
    await tester.pumpAndSettle();
    expect(mayGoOnline, isTrue);
    expect(server.bodies['PUT $_path'], {'version': customerSharingVersion});

    await tester.tap(find.text('go online'));
    await tester.pumpAndSettle();
    expect(terms, findsNothing);
    expect(mayGoOnline, isTrue);
  });

  testWidgets('an agreement that did not reach the server is not claimed', (
    tester,
  ) async {
    final server = await goOnline(tester, _says());
    server.answers['PUT $_path'] = (0, null);
    await tester.tap(find.text('Agree'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(mayGoOnline, isFalse);
  });

  testWidgets('words this app does not have are left to the server', (
    tester,
  ) async {
    await goOnline(tester, _says(version: 'newer'));
    expect(terms, findsNothing);
    expect(mayGoOnline, isTrue);
  });
}
