import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worker_app/core/network/backend.dart';
import 'package:worker_app/core/push/push_service.dart';
import 'package:worker_app/features/auth/data/session.dart';
import 'package:worker_app/features/jobs/data/push_registration.dart';
import 'package:worker_app/features/jobs/data/work_store.dart';

import 'live_support.dart';
import 'server_double.dart';

const _register = 'PUT /notifications/devices';
const _offers = 'GET /experts/me/offers/current';

class _Push implements PushService {
  String? current = 'token-1';
  Map<String, dynamic>? launch;
  int forgotten = 0;
  final changes = StreamController<String>.broadcast();
  final foreground = StreamController<Map<String, dynamic>>.broadcast();
  final taps = StreamController<Map<String, dynamic>>.broadcast();

  @override
  String get platform => 'ANDROID';
  @override
  Future<String?> token() async => current;
  @override
  Stream<String> get tokenChanges => changes.stream;
  @override
  Stream<Map<String, dynamic>> get received => foreground.stream;
  @override
  Stream<Map<String, dynamic>> get opened => taps.stream;
  @override
  Future<Map<String, dynamic>?> launchedBy() async => launch;
  @override
  Future<void> forget() async => forgotten++;
}

const _offer = <String, dynamic>{'type': 'JOB_OFFER', 'offerId': 'o1'};
const Map<String, Object?> _job = {
  'offerId': 'o1',
  'answerWithinSeconds': 30,
  'job': {'id': 'j1', 'service': 'Cleaning', 'durationMinutes': 60},
};

void main() {
  late _Push push;
  late FakeServer server;
  late MemoryTokens tokens;
  late ProviderContainer c;

  /// Waits until the requests stop: the first ones of a run are slow.
  Future<void> settle() async {
    var seen = -1;
    while (seen != server.calls.length) {
      seen = server.calls.length;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<void> start({bool online = true, Object? offer = _job}) async {
    server = FakeServer({
      'GET /experts/me': (200, {'online': online}),
      'GET /experts/me/today': (
        200,
        {'jobsToday': 0, 'earnedToday': 0, 'minutesToday': 0},
      ),
      'GET /experts/me/jobs/active': (200, null),
      _offers: (200, offer),
      _register: (200, null),
    });
    tokens = MemoryTokens()..access = 'access';
    await tokens.save(access: 'access', refresh: 'refresh');
    c = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(
          Backend(
            Dio(BaseOptions(baseUrl: 'http://server'))
              ..httpClientAdapter = server,
            tokens,
          ),
        ),
        pushServiceProvider.overrideWithValue(push),
      ],
    );
    addTearDown(c.dispose);
    c.listen(pushRegistrationProvider, (_, _) {});
    c.listen(workProvider, (_, _) {});
    c.read(sessionProvider.notifier).apply({'phone': '9876543210'});
    await settle();
  }

  setUp(() => push = _Push());

  int count(String call) => server.calls.where((x) => x == call).length;

  test('the signed-in expert registers this phone', () async {
    await start();

    expect(server.bodies[_register], {
      'token': 'token-1',
      'platform': 'ANDROID',
    });
  });

  test('a changed token is registered again', () async {
    await start();
    push.changes.add('token-2');
    await settle();

    expect((server.bodies[_register] as Map)['token'], 'token-2');
  });

  test('a push with the app on screen fetches the offer once', () async {
    await start();
    push.foreground
      ..add(_offer)
      ..add(_offer);
    await settle();

    expect(c.read(workProvider).offer?.offerId, 'o1');
    expect(c.read(workProvider).offered, 1);
  });

  test('a tap on the notification opens the offer', () async {
    await start();
    push.taps.add(_offer);
    await settle();

    expect(c.read(workProvider).offer?.offerId, 'o1');
    expect(c.read(loadErrorProvider), isNull);
  });

  test('a tap that starts the app opens the offer', () async {
    push.launch = _offer;
    await start();

    expect(c.read(workProvider).offer?.offerId, 'o1');
  });

  test('a tap on an expired or withdrawn offer says so', () async {
    await start(offer: null);
    push.taps.add(_offer);
    await settle();

    expect(c.read(workProvider).offer, isNull);
    expect(c.read(loadErrorProvider)?.code, 'OFFER_GONE');
  });

  test('what the message claims is never used, only the server', () async {
    await start();
    push.taps.add({'type': 'JOB_OFFER', 'offerId': 'somebody-elses'});
    await settle();

    expect(c.read(workProvider).offer?.offerId, 'o1');
  });

  test('other messages ask for nothing', () async {
    await start();
    final before = count(_offers);
    push.taps.add({'type': 'JOB_ASSIGNED'});
    await settle();

    expect(count(_offers), before);
  });

  test('signing out takes this phone off the server, then goes', () async {
    await start();
    server.calls.clear();
    c.read(sessionProvider.notifier).signOut();
    await settle();

    expect(server.calls, [
      'DELETE /notifications/devices?token=token-1',
      'PUT /experts/me/availability',
      'POST /auth/logout',
    ]);
    expect(server.bodies['PUT /experts/me/availability'], {'online': false});
    expect(server.bodies['POST /auth/logout'], {'refreshToken': 'refresh'});
    expect(push.forgotten, 1);
    expect(await tokens.readRefreshToken(), isNull);
    push.changes.add('token-3');
    await settle();
    expect(count(_register), 0);
  });

  test('signing out without a connection still signs out', () async {
    await start();
    for (final call in [
      'DELETE /notifications/devices?token=token-1',
      'PUT /experts/me/availability',
      'POST /auth/logout',
    ]) {
      server.answers[call] = (0, null);
    }
    c.read(sessionProvider.notifier).signOut();
    await settle();

    expect(c.read(sessionProvider).signedIn, isFalse);
    expect(push.forgotten, 1);
    expect(await tokens.readRefreshToken(), isNull);
  });
}
