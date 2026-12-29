import 'package:customer_app/core/network/backend.dart';
import 'package:customer_app/features/auth/data/session.dart';
import 'package:customer_app/features/auth/domain/auth_args.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'live_support.dart';
import 'server_double.dart';

void main() {
  test('signing in through the OTP widget keeps the profile for an offline '
      'restart', () async {
    final server = FakeServer({
      'POST /auth/verify-widget': (
        200,
        {
          'accessToken': 'a',
          'refreshToken': 'r',
          'user': {'name': 'Asha Rao', 'phone': '9812345678'},
        },
      ),
    });
    final tokens = MemoryTokens();
    final c = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(
          Backend(
            Dio(BaseOptions(baseUrl: 'http://server'))
              ..httpClientAdapter = server,
            tokens,
          ),
        ),
      ],
    );
    addTearDown(c.dispose);

    await c
        .read(sessionProvider.notifier)
        .verifyWidget(const AuthArgs(phone: '9812345678'), 'widget-token');

    expect(await tokens.readProfile(), contains('Asha Rao'));
  });
}
