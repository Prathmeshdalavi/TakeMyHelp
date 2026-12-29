import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/backend.dart';

/// Sends and checks the SMS code with MSG91's OTP widget. The app never sees
/// the code's secret; a correct code gives an access token that the backend
/// then confirms with MSG91.
class Msg91Widget {
  bool _ready = false;

  void _init() {
    if (_ready) return;
    OTPWidget.initializeWidget(
      AppConfig.msg91WidgetId,
      AppConfig.msg91WidgetToken,
    );
    _ready = true;
  }

  /// Sends the code. Returns the request id that retry and verify need.
  Future<String> send(String phone) =>
      _call(() => OTPWidget.sendOTP({'identifier': '91$phone'}));

  /// Sends the code again by SMS.
  Future<void> retry(String reqId) =>
      _call(() => OTPWidget.retryOTP({'reqId': reqId, 'retryChannel': 11}));

  /// Checks the code. Returns the access token for the backend.
  Future<String> verify(String reqId, String otp) =>
      _call(() => OTPWidget.verifyOTP({'reqId': reqId, 'otp': otp}));

  Future<String> _call(Future<Map<String, dynamic>?> Function() run) async {
    _init();
    final Map<String, dynamic>? result;
    try {
      result = await run();
    } catch (e) {
      throw _failure(e.toString());
    }
    // MSG91 answers {"type": "success", "message": "<request id or token>"}.
    final message = result?['message']?.toString() ?? '';
    if (result == null || result['type'] != 'success') {
      throw _failure(message);
    }
    return message;
  }

  static AppException _failure(String raw) {
    final text = raw.toLowerCase();
    if (text.contains('invalid') || text.contains('incorrect')) {
      return const AppException(
        'OTP_INVALID',
        'Incorrect OTP. Please try again.',
      );
    }
    if (text.contains('limit') || text.contains('too many')) {
      return const AppException(
        'RATE_LIMITED',
        'Too many attempts. Please try again later.',
      );
    }
    return const AppException(
      'SMS_UNAVAILABLE',
      'Could not complete that. Please try again.',
    );
  }
}

final msg91WidgetProvider = Provider<Msg91Widget>((ref) => Msg91Widget());

/// Whether this build was given the widget's settings.
final msg91EnabledProvider = Provider<bool>((ref) => AppConfig.msg91Enabled);

/// The widget is used only with a server, which has to confirm its token.
final msg91InUseProvider = Provider<bool>(
  (ref) =>
      ref.watch(msg91EnabledProvider) && ref.watch(backendProvider) != null,
);
