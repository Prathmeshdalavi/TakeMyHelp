import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's side of push messages. Replaced in tests.
abstract class PushService {
  /// "ANDROID" or "IOS", as the server records it.
  String get platform;

  /// This phone's address for pushes, or null when there is none yet.
  Future<String?> token();

  Stream<String> get tokenChanges;

  /// Messages that arrive with the app on screen, where the phone shows no
  /// notification of its own.
  Stream<Map<String, dynamic>> get received;

  /// Taps on a notification while the app was in the background.
  Stream<Map<String, dynamic>> get opened;

  /// The tap that started the app, if one did.
  Future<Map<String, dynamic>?> launchedBy();

  /// Gives up the address, so nothing more reaches this phone.
  Future<void> forget();
}

/// Firebase settings, given at build time with `--dart-define`. They identify
/// the app and are not secrets; the server's key never goes near the phone.
const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');

class FirebasePush implements PushService {
  FirebasePush();

  late final Future<FirebaseMessaging> _ready = _start();

  Future<FirebaseMessaging> _start() async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        projectId: _projectId,
        messagingSenderId: _senderId,
      ),
    );
    final messaging = FirebaseMessaging.instance;
    // Android is asked for notifications when the worker goes online.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await messaging.requestPermission();
    }
    return messaging;
  }

  @override
  String get platform =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID';

  @override
  // ignore: deprecated_member_use
  Future<String?> token() async => (await _ready).getToken();

  @override
  Stream<String> get tokenChanges async* {
    // ignore: deprecated_member_use
    yield* (await _ready).onTokenRefresh;
  }

  @override
  Stream<Map<String, dynamic>> get received async* {
    await _ready;
    yield* FirebaseMessaging.onMessage.map((m) => m.data);
  }

  @override
  Stream<Map<String, dynamic>> get opened async* {
    await _ready;
    yield* FirebaseMessaging.onMessageOpenedApp.map((m) => m.data);
  }

  @override
  Future<Map<String, dynamic>?> launchedBy() async =>
      (await (await _ready).getInitialMessage())?.data;

  @override
  // ignore: deprecated_member_use
  Future<void> forget() async => (await _ready).deleteToken();
}

/// Null when the app was built without Firebase settings: offers then arrive
/// only while the app is running, as before.
final pushServiceProvider = Provider<PushService?>(
  (ref) =>
      _apiKey.isEmpty ||
          _appId.isEmpty ||
          _projectId.isEmpty ||
          _senderId.isEmpty
      ? null
      : FirebasePush(),
);
