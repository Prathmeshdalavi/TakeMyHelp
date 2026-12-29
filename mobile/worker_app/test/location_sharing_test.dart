import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' show AndroidSettings, AppleSettings;
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:worker_app/core/location/location_consent.dart';
import 'package:worker_app/core/location/location_service.dart';
import 'package:worker_app/core/network/backend.dart';
import 'package:worker_app/features/auth/data/session.dart';
import 'package:worker_app/features/jobs/data/location_sharing.dart';
import 'package:worker_app/features/jobs/data/work_store.dart';
import 'package:worker_app/features/jobs/presentation/location_disclosure.dart';

import 'live_support.dart';
import 'server_double.dart';

const _call = 'PUT /experts/me/location';
const _availability = 'PUT /experts/me/availability';
const _channel = MethodChannel('takemyhelp/notifications');

Position _position(double latitude, double longitude, double accuracy) =>
    Position(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      timestamp: DateTime(2026),
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

/// A phone with a scripted location service.
class _Phone extends GeolocatorPlatform {
  bool serviceOn = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission answer = LocationPermission.whileInUse;
  double latitude = 19.2;
  double longitude = 72.97;
  double accuracy = 10;
  Object? failure;
  int streams = 0;
  Completer<void>? hold;
  int asked = 0;

  /// The background stream: the foreground service lives as long as someone
  /// listens to it.
  StreamController<Position>? stream;
  LocationSettings? streamSettings;

  bool get listening => stream?.hasListener ?? false;

  /// What Android does when location is switched off: an error, and then
  /// nothing ever again on this stream.
  void dropStream() =>
      stream!.addError(const LocationServiceDisabledException());

  void move(double latitude) =>
      stream!.add(_position(latitude, longitude, accuracy));

  @override
  Future<bool> isLocationServiceEnabled() async => serviceOn;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    asked++;
    return permission = answer;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    await hold?.future;
    if (failure != null) throw failure!;
    return _position(latitude, longitude, accuracy);
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streamSettings = locationSettings;
    streams++;
    return (stream = StreamController<Position>()).stream;
  }
}

class _Consent implements LocationConsent {
  String? phone = '9876543210';

  @override
  Future<bool> given(String phone) async => this.phone == phone;

  @override
  Future<void> give(String phone) async => this.phone = phone;
}

void main() {
  late _Phone phone;
  late _Consent consent;
  late FakeServer server;
  late ProviderContainer c;
  late bool notificationsAllowed;

  setUp(() {
    phone = _Phone();
    consent = _Consent();
    notificationsAllowed = true;
    GeolocatorPlatform.instance = phone;
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (_) async => notificationsAllowed);
  });

  int sent() => server.calls.where((call) => call == _call).length;

  Object? latitudeSent() => (server.bodies[_call] as Map?)?['latitude'];

  /// Walks the states in the order a phone goes through them.
  void lifecycle(WidgetTester tester, AppLifecycleState to) {
    const order = [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    var at = order.indexOf(tester.binding.lifecycleState!);
    final goal = order.indexOf(to);
    while (at != goal) {
      at += goal > at ? 1 : -1;
      tester.binding.handleAppLifecycleStateChanged(order[at]);
    }
  }

  void lockPhone(WidgetTester tester) =>
      lifecycle(tester, AppLifecycleState.paused);

  void openApp(WidgetTester tester) =>
      lifecycle(tester, AppLifecycleState.resumed);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// A signed-in expert, offline, with the app in front.
  Future<void> start(WidgetTester tester) async {
    server = FakeServer({
      'GET /experts/me': (200, {'online': false}),
      'PUT /experts/me/availability': (200, null),
      _call: (200, null),
    });
    c = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(
          Backend(
            Dio(BaseOptions(baseUrl: 'http://server'))
              ..httpClientAdapter = server,
            MemoryTokens(),
          ),
        ),
        locationConsentProvider.overrideWithValue(consent),
      ],
    );
    addTearDown(c.dispose);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    c.read(sessionProvider.notifier).apply({'phone': '9876543210'});
    c.listen(locationSharingProvider, (_, _) {});
    await settle(tester);
    // What the server says once the expert has gone online.
    server.answers['GET /experts/me'] = (200, {'online': true});
  }

  Future<void> online(WidgetTester tester, [bool value = true]) async {
    unawaited(c.read(workProvider.notifier).setOnline(value));
    await settle(tester);
  }

  Future<void> tick(WidgetTester tester) async {
    await tester.pump(locationEvery);
    await tester.pump(const Duration(milliseconds: 100));
  }

  Sharing sharing() => c.read(locationSharingProvider);

  group('while online', () {
    testWidgets('sends at once, then every 15 seconds', (tester) async {
      await start(tester);
      await online(tester);

      expect(sent(), 1);
      expect(server.bodies[_call], {
        'latitude': 19.2,
        'longitude': 72.97,
        'accuracyMeters': 10.0,
      });
      expect(sharing(), (on: true, problem: null, stalled: false));
      await tick(tester);
      await tick(tester);
      expect(sent(), 3);
      await online(tester, false);
    });

    testWidgets('sends the newest stream position, once per tick', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      phone
        ..move(19.3)
        ..move(19.4);
      await settle(tester);
      expect(sent(), 1);

      await tick(tester);
      expect(sent(), 2);
      expect(latitudeSent(), 19.4);
      await online(tester, false);
    });

    testWidgets('Android keeps a notification up in the background', (
      tester,
    ) async {
      await start(tester);
      await online(tester);

      final settings = phone.streamSettings! as AndroidSettings;
      final notice = settings.foregroundNotificationConfig!;
      expect(notice.setOngoing, isTrue);
      expect(notice.enableWakeLock, isTrue);
      expect(settings.intervalDuration, locationEvery);
      await online(tester, false);
    });

    testWidgets('iOS allows background updates and shows the indicator', (
      tester,
    ) async {
      await start(tester);
      await online(tester);

      final settings = phone.streamSettings! as AppleSettings;
      expect(settings.allowBackgroundLocationUpdates, isTrue);
      expect(settings.showBackgroundLocationIndicator, isTrue);
      expect(settings.pauseLocationUpdatesAutomatically, isFalse);
      await online(tester, false);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('background and foreground', () {
    testWidgets('carries on with the phone locked, and after', (tester) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      phone.move(19.5);
      await tick(tester);

      expect(phone.listening, isTrue);
      expect(sent(), 2);
      expect(latitudeSent(), 19.5);

      openApp(tester);
      await tick(tester);
      expect(sent(), 3);
      await online(tester, false);
    });

    testWidgets('does not start the service from the background', (
      tester,
    ) async {
      await start(tester);
      lockPhone(tester);
      await online(tester);
      await tick(tester);
      expect(phone.stream, isNull);
      expect(sent(), 0);

      openApp(tester);
      await settle(tester);
      expect(phone.listening, isTrue);
      expect(sent(), 1);
      await online(tester, false);
    });

    testWidgets('without notifications it stops off screen', (tester) async {
      notificationsAllowed = false;
      await start(tester);
      await online(tester);
      expect(phone.stream, isNull);
      expect(sent(), 1);
      expect(
        sharing().problem,
        'Allow notifications to get jobs while your phone is locked.',
      );

      lockPhone(tester);
      await tick(tester);
      expect(sent(), 1);

      openApp(tester);
      await settle(tester);
      expect(sent(), 2);
      await online(tester, false);
    });

    testWidgets('closing the app ends it', (tester) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await tick(tester);

      expect(phone.listening, isFalse);
      expect(sent(), 1);
    });
  });

  group('stopping', () {
    testWidgets('nothing is read, asked or sent while offline', (tester) async {
      phone.permission = LocationPermission.denied;
      await start(tester);
      await tick(tester);

      expect(phone.asked, 0);
      expect(phone.stream, isNull);
      expect(sent(), 0);
    });

    testWidgets('going offline ends the service at once, even locked', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      c.read(workProvider.notifier).wentOffDuty();

      // No frame has been drawn since.
      expect(phone.listening, isFalse);
      await tick(tester);
      expect(sent(), 1);
      expect(sharing(), (on: false, problem: null, stalled: false));
    });

    testWidgets('signing out ends it at once, even locked', (tester) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      c.read(sessionProvider.notifier).signOut();

      expect(phone.listening, isFalse);
      await tick(tester);
      expect(sent(), 1);
    });

    testWidgets('the server taking the expert off duty ends it', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      server.answers['GET /experts/me'] = (200, {'online': false});
      for (var i = 0; i < 4; i++) {
        await tick(tester);
      }

      expect(c.read(workProvider).online, isFalse);
      expect(phone.listening, isFalse);
      final before = sent();
      await tick(tester);
      expect(sent(), before);
    });

    testWidgets('revoked permission ends it and takes them offline', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      phone.permission = LocationPermission.deniedForever;
      await tick(tester);
      await settle(tester);

      expect(phone.listening, isFalse);
      expect(sent(), 1);
      expect(c.read(workProvider).online, isFalse);
      expect(server.bodies[_availability], {'online': false});
      expect(sharing(), (
        on: false,
        problem:
            "Location is blocked. Allow it in your phone's settings. "
            'You are now offline.',
        stalled: false,
      ));
    });

    testWidgets('allowed again, going online shares again', (tester) async {
      phone.permission = LocationPermission.deniedForever;
      await start(tester);
      await online(tester);
      await settle(tester);
      expect(c.read(workProvider).online, isFalse);

      // Still blocked: they cannot stay online.
      await online(tester);
      await settle(tester);
      expect(c.read(workProvider).online, isFalse);
      expect(sent(), 0);

      phone.permission = LocationPermission.whileInUse;
      await online(tester);
      expect(c.read(workProvider).online, isTrue);
      expect(sent(), 1);
      expect(sharing(), (on: true, problem: null, stalled: false));
      await online(tester, false);
    });

    testWidgets('a visit under way is not taken offline', (tester) async {
      await start(tester);
      server.answers['GET /experts/me/jobs/active'] = (
        200,
        {'id': 'j1', 'service': 'Cleaning', 'durationMinutes': 60},
      );
      server.answers['GET /experts/me'] = (200, {'online': true});
      server.answers['GET /experts/me/today'] = (
        200,
        {'jobsToday': 0, 'earnedToday': 0, 'minutesToday': 0},
      );
      // Not awaited: its requests only move while frames are pumped.
      unawaited(c.read(workProvider.notifier).restore());
      await settle(tester);
      await settle(tester);
      expect(c.read(workProvider).active, isNotNull);
      phone.permission = LocationPermission.deniedForever;
      await tick(tester);

      expect(c.read(workProvider).active, isNotNull);
      expect(c.read(workProvider).online, isTrue);
      expect(sharing().stalled, isTrue);
      await online(tester, false);
    });

    testWidgets('if the server cannot be told, it is tried again', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      server.answers[_availability] = (0, null);
      phone.permission = LocationPermission.deniedForever;
      await tick(tester);
      await settle(tester);
      expect(c.read(workProvider).online, isTrue);
      expect(sharing().stalled, isTrue);

      server.answers[_availability] = (200, null);
      await tick(tester);
      await settle(tester);
      expect(c.read(workProvider).online, isFalse);
    });

    testWidgets('a fix that arrives after going offline is dropped', (
      tester,
    ) async {
      phone.hold = Completer<void>();
      await start(tester);
      await online(tester);
      await online(tester, false);
      phone.hold!.complete();
      await settle(tester);

      expect(sent(), 0);
    });

    testWidgets('nothing is shared until the disclosure is accepted', (
      tester,
    ) async {
      consent.phone = null;
      await start(tester);
      await online(tester);
      await tick(tester);

      expect(phone.stream, isNull);
      expect(sent(), 0);
      expect(
        sharing().problem,
        'Location sharing is off. Go offline and online again.',
      );
      await online(tester, false);
    });
  });

  group('location switched off and on again', () {
    testWidgets('on screen the stream starts again', (tester) async {
      await start(tester);
      await online(tester);
      expect(phone.streams, 1);

      phone
        ..serviceOn = false
        ..dropStream();
      await tick(tester);
      expect(sharing().problem, 'Turn on location to get job requests.');
      expect(sharing().stalled, isTrue);
      expect(sent(), 1);

      phone.serviceOn = true;
      await tick(tester);
      expect(phone.streams, 2);
      expect(phone.listening, isTrue);
      expect(sharing(), (on: true, problem: null, stalled: false));
      phone.move(19.6);
      await tick(tester);
      expect(latitudeSent(), 19.6);
      await online(tester, false);
    });

    testWidgets('locked it keeps sending, and the stream returns on screen', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      lockPhone(tester);
      phone
        ..serviceOn = false
        ..dropStream();
      await tick(tester);
      expect(sent(), 1);

      phone
        ..serviceOn = true
        ..latitude = 19.7;
      await tick(tester);
      // The service must stay: Android would not let it start again from here.
      expect(phone.listening, isTrue);
      expect(phone.streams, 1);
      expect(sent(), 2);
      expect(latitudeSent(), 19.7);

      openApp(tester);
      await settle(tester);
      expect(phone.streams, 2);
      expect(sent(), 3);
      await online(tester, false);
    });

    testWidgets('a stream that goes silent is started again', (tester) async {
      await start(tester);
      await online(tester);
      for (var i = 0; i < 6; i++) {
        phone.move(19.3);
        await tick(tester);
      }
      expect(phone.streams, 1);

      for (var i = 0; i < 5; i++) {
        await tick(tester);
      }
      expect(phone.streams, 2);
      await online(tester, false);
    });

    testWidgets('permission taken and given back during a visit', (
      tester,
    ) async {
      await start(tester);
      await online(tester);
      server.answers['GET /experts/me/jobs/active'] = (
        200,
        {'id': 'j1', 'service': 'Cleaning', 'durationMinutes': 60},
      );
      server.answers['GET /experts/me'] = (200, {'online': true});
      server.answers['GET /experts/me/today'] = (
        200,
        {'jobsToday': 0, 'earnedToday': 0, 'minutesToday': 0},
      );
      // Not awaited: its requests only move while frames are pumped.
      unawaited(c.read(workProvider.notifier).restore());
      await settle(tester);
      await settle(tester);
      expect(c.read(workProvider).active, isNotNull);
      phone.permission = LocationPermission.denied;
      await tick(tester);
      expect(phone.listening, isFalse);
      expect(sharing().stalled, isTrue);

      phone.permission = LocationPermission.whileInUse;
      await tick(tester);
      expect(phone.listening, isTrue);
      expect(sharing(), (on: true, problem: null, stalled: false));
      await online(tester, false);
    });
  });

  group('problems', () {
    testWidgets('location switched off is said, and recovers', (tester) async {
      phone.serviceOn = false;
      await start(tester);
      await online(tester);
      expect(sharing().problem, 'Turn on location to get job requests.');
      expect(sharing().stalled, isTrue);
      expect(c.read(workProvider).online, isTrue);
      expect(sent(), 0);

      phone.serviceOn = true;
      await tick(tester);
      expect(sharing(), (on: true, problem: null, stalled: false));
      expect(sent(), 1);
      await online(tester, false);
    });

    testWidgets('permission is asked once, then a no is explained', (
      tester,
    ) async {
      phone
        ..permission = LocationPermission.denied
        ..answer = LocationPermission.denied;
      await start(tester);
      await online(tester);
      lockPhone(tester);
      openApp(tester);
      await tick(tester);

      expect(phone.asked, 1);
      expect(
        sharing().problem,
        'Location permission was not given. You are now offline.',
      );
      expect(c.read(workProvider).online, isFalse);
      expect(sent(), 0);
    });

    testWidgets('a yes to the permission question starts sharing', (
      tester,
    ) async {
      phone.permission = LocationPermission.denied;
      await start(tester);
      await online(tester);

      expect(phone.asked, 1);
      expect(sent(), 1);
      await online(tester, false);
    });

    testWidgets('a timeout is explained and tried again', (tester) async {
      phone.failure = TimeoutException('no fix');
      await start(tester);
      await online(tester);
      expect(sharing().problem, 'Could not get your location. Trying again.');

      phone.failure = null;
      await tick(tester);
      expect(sharing().problem, isNull);
      expect(sent(), 1);
      await online(tester, false);
    });

    testWidgets('a rough fix is flagged and left to the server', (
      tester,
    ) async {
      phone.accuracy = 2000;
      await start(tester);
      await online(tester);

      expect(
        sharing().problem,
        'Your location is not exact enough for job requests.',
      );
      expect(sharing().stalled, isTrue);
      expect(sent(), 1);
      await online(tester, false);
    });

    testWidgets('0,0 and impossible coordinates are never sent', (
      tester,
    ) async {
      phone
        ..latitude = 0
        ..longitude = 0;
      await start(tester);
      await online(tester);
      phone.latitude = double.nan;
      await tick(tester);
      phone
        ..latitude = 91
        ..longitude = 10;
      await tick(tester);

      expect(sent(), 0);
      await online(tester, false);
    });

    testWidgets('a failed upload is tried again at the next tick', (
      tester,
    ) async {
      await start(tester);
      server.answers[_call] = (0, null);
      await online(tester);
      expect(sent(), 1);
      expect(sharing().problem, isNull);

      server.answers[_call] = (200, null);
      await tick(tester);
      expect(sent(), 2);
      await online(tester, false);
    });
  });

  group('disclosure', () {
    Future<bool?> ask(WidgetTester tester, String tap) async {
      await start(tester);
      bool? agreed;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async =>
                    agreed = await agreeToLocation(context, ref),
                child: const Text('go online'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go online'));
      await tester.pumpAndSettle();
      expect(find.textContaining('your phone is locked'), findsOneWidget);
      await tester.tap(find.text(tap));
      await tester.pumpAndSettle();
      return agreed;
    }

    testWidgets('agreeing is remembered', (tester) async {
      consent.phone = null;
      expect(await ask(tester, 'Agree'), isTrue);
      expect(consent.phone, '9876543210');
    });

    testWidgets('"Not now" means no', (tester) async {
      consent.phone = null;
      expect(await ask(tester, 'Not now'), isFalse);
      expect(consent.phone, isNull);
    });
  });
}
