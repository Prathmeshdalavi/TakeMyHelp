import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/backend.dart';
import '../../../core/push/push_service.dart';
import '../../auth/data/session.dart';
import 'work_store.dart';

/// Keeps the server told where to push for the signed-in expert, and acts on
/// what arrives.
///
/// A push is only a nudge: whatever it says, the offer itself is read from the
/// server, which decides who may see and answer it.
class PushRegistration extends Notifier<void> {
  @override
  void build() {
    final push = ref.watch(pushServiceProvider);
    if (push == null || ref.watch(backendProvider) == null) return;
    final subscriptions = <StreamSubscription<Object?>>[];
    ref.onDispose(() {
      for (final s in subscriptions) {
        s.cancel();
      }
    });
    // A phone without Google services, or a wrong setting, must not stop the
    // app: polling still finds offers.
    void ignore(Object _) {}
    subscriptions.addAll([
      push.tokenChanges.listen(_register, onError: ignore),
      push.received.listen((m) => _react(m, tapped: false), onError: ignore),
      push.opened.listen((m) => _react(m, tapped: true), onError: ignore),
    ]);
    // Signing in, and going online again after a registration that failed.
    ref.listen(sessionProvider.select((s) => s.signedIn), (_, _) => _sync());
    ref.listen(workProvider.select((s) => s.online), (_, _) => _sync());
    Future.microtask(() async {
      if (!ref.mounted) return;
      await _sync();
      try {
        final tap = await push.launchedBy();
        if (tap != null && ref.mounted) await _react(tap, tapped: true);
      } catch (_) {}
    });
  }

  Future<void> _sync() async {
    if (!ref.read(sessionProvider).signedIn) return;
    try {
      final token = await ref.read(pushServiceProvider)!.token();
      if (token != null && ref.mounted) await _register(token);
    } catch (_) {
      // Tried again the next time they go online.
    }
  }

  Future<void> _register(String token) async {
    if (!ref.mounted || !ref.read(sessionProvider).signedIn) return;
    try {
      await ref.read(backendProvider)!.put('/notifications/devices', {
        'token': token,
        'platform': ref.read(pushServiceProvider)!.platform,
      });
    } on AppException {
      // Tried again the next time they go online.
    }
  }

  Future<void> _react(
    Map<String, dynamic> message, {
    required bool tapped,
  }) async {
    if (message['type'] != 'JOB_OFFER') return;
    if (!ref.read(sessionProvider).signedIn) return;
    final work = ref.read(workProvider.notifier);
    // A tap can start the app, before it knows that the expert is online.
    if (!ref.read(workProvider).online) await work.restore();
    if (!ref.mounted) return;
    await work.pollOffer();
    if (!ref.mounted || !tapped) return;
    final now = ref.read(workProvider);
    if (now.offer == null && now.active == null) {
      ref
          .read(loadErrorProvider.notifier)
          .report(
            const AppException(
              'OFFER_GONE',
              'That job request is no longer available',
            ),
          );
    }
  }
}

final pushRegistrationProvider = NotifierProvider<PushRegistration, void>(
  PushRegistration.new,
);
