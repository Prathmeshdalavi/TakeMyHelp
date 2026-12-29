import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/backend.dart';
import 'msg91_widget.dart';

/// The sign-in calls that need no session.
class AuthRepository {
  AuthRepository([this._backend, this._widget]);

  final Backend? _backend;
  final Msg91Widget? _widget;

  /// Demo login: this number already has a verified expert account.
  static const demoPhone = '9876543210';
  static const demoOtp = '1234';

  /// Whether the office has approved this number for worker sign-up (or the
  /// worker already joined). Throws nothing for a number that is not approved.
  Future<bool> isApproved(String phone) async {
    final backend = _backend;
    if (backend == null) return true;
    final data = await backend.post('/auth/worker/check-phone', {
      'phone': phone,
    });
    return (data! as Map)['allowed'] != false;
  }

  /// Sends the code with MSG91's widget. Returns the request id the code
  /// check needs.
  Future<String> sendWidgetOtp(String phone) => _widget!.send(phone);

  Future<void> resendWidgetOtp(String reqId) => _widget!.retry(reqId);

  Future<void> sendOtp(String phone) async {
    final backend = _backend;
    if (backend == null) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return;
    }
    await backend.post('/auth/send-otp', {'phone': phone});
  }

  /// Demo only: with a server the session verifies the code.
  Future<bool> verifyOtp(String phone, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return code == demoOtp;
  }

  /// Demo only.
  bool isRegistered(String phone) => phone == demoPhone;
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(backendProvider),
    AppConfig.msg91Enabled ? ref.watch(msg91WidgetProvider) : null,
  ),
);
