import 'dart:convert';
import 'dart:typed_data';

import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/network/backend.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'live_support.dart';

class _Server implements HttpClientAdapter {
  String? authorization;
  Object? sent;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    authorization = options.headers['Authorization'] as String?;
    sent = options.data;
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': null}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('signing out says who, so the server can end the session', () async {
    final server = _Server();
    final tokens = MemoryTokens();
    await tokens.save(access: 'access', refresh: 'refresh');
    // The app's own client, which decides which requests carry the token.
    final container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(tokens)],
    );
    addTearDown(container.dispose);
    final dio = container.read(dioProvider)..httpClientAdapter = server;

    await Backend(dio, tokens).endSession();

    expect(server.authorization, 'Bearer access');
    expect(server.sent, {'refreshToken': 'refresh'});
    expect(await tokens.readRefreshToken(), isNull);
  });
}
