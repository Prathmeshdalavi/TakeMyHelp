import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Who has read and accepted the location disclosure on this phone.
class LocationConsent {
  const LocationConsent();

  static const _key = 'location_consent';

  Future<bool> given(String phone) async {
    try {
      return await const FlutterSecureStorage().read(key: _key) == phone;
    } catch (_) {
      return false;
    }
  }

  Future<void> give(String phone) =>
      const FlutterSecureStorage().write(key: _key, value: phone);
}

final locationConsentProvider = Provider<LocationConsent>(
  (ref) => const LocationConsent(),
);
