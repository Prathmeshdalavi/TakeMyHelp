import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:worker_app/app/router/routes.dart';
import 'package:worker_app/core/errors/app_exception.dart';
import 'package:worker_app/core/network/backend.dart';
import 'package:worker_app/features/auth/data/msg91_widget.dart';

import 'live_support.dart';
import 'server_double.dart';
import 'test_app.dart';

/// Stands in for MSG91: the code 123456 is right.
class _Widget implements Msg91Widget {
  final sent = <String>[];
  var retries = 0;

  @override
  Future<String> send(String phone) async {
    sent.add(phone);
    return 'req-1';
  }

  @override
  Future<void> retry(String reqId) async => retries++;

  @override
  Future<String> verify(String reqId, String otp) async {
    if (otp != '123456') {
      throw const AppException('OTP_INVALID', 'Incorrect OTP.');
    }
    return 'widget-token';
  }
}

void main() {
  const verifyCall = 'POST /auth/worker/verify-widget';

  testWidgets('with MSG91 on, the app sends the code itself and the server '
      'confirms the token', (tester) async {
    final server = FakeServer({
      'POST /auth/worker/check-phone': (200, {'allowed': true}),
      verifyCall: (200, {'accessToken': 'a', 'refreshToken': 'r'}),
      'GET /experts/me': (200, {'phone': '+919812345678'}),
    });
    final msg91 = _Widget();
    final tokens = MemoryTokens();
    final container = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(
          Backend(
            Dio(BaseOptions(baseUrl: 'http://server'))
              ..httpClientAdapter = server,
            tokens,
          ),
        ),
        msg91EnabledProvider.overrideWithValue(true),
        msg91WidgetProvider.overrideWithValue(msg91),
      ],
    );
    await pumpApp(tester, Routes.login, container: container);

    await tester.enterText(find.byType(EditableText).first, '9812345678');
    await tester.pump();
    await tester.tap(find.text('Get OTP'));
    await pumpFor(tester, 800);
    expect(msg91.sent, ['9812345678']);
    expect(server.calls, isNot(contains('POST /auth/send-otp')));

    await tester.enterText(find.byType(EditableText).last, '111111');
    await pumpFor(tester, 800);
    expect(server.calls, isNot(contains(verifyCall)));
    expect(find.text('Incorrect OTP. Try again.'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).last, '123456');
    await pumpFor(tester, 800);
    expect(server.bodies[verifyCall], {
      'phone': '9812345678',
      'accessToken': 'widget-token',
    });
    expect(tokens.refresh, 'r');
  });
}
