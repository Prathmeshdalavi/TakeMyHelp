import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../errors/app_exception.dart';

typedef GeoFix = ({double latitude, double longitude, double accuracy});

/// The permission is missing: nothing may be read until it is given.
const locationDenied = 'LOCATION_DENIED';

/// No position right now; a later try may get one.
const locationUnavailable = 'LOCATION_UNAVAILABLE';

/// How often a position is wanted.
const locationEvery = Duration(seconds: 15);

/// On Android the phone's own location service is used. Google's would first
/// ask the worker to accept its "Location Accuracy" terms, and gives nothing
/// to one who says no.
LocationSettings _settings() {
  const accuracy = LocationAccuracy.high;
  const limit = Duration(seconds: 20);
  return defaultTargetPlatform == TargetPlatform.android
      ? AndroidSettings(
          accuracy: accuracy,
          timeLimit: limit,
          forceLocationManager: true,
        )
      : const LocationSettings(accuracy: accuracy, timeLimit: limit);
}

/// Settings that keep positions coming with the app minimised or the phone
/// locked. Android runs a foreground service with a notification that stays up;
/// iOS shows its blue location indicator. Both end when the stream is cancelled.
///
/// [customerMaySee] when the worker has agreed to be seen by the customer they
/// travel to, which the notification then says.
LocationSettings _backgroundSettings({required bool customerMaySee}) {
  const accuracy = LocationAccuracy.high;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => AndroidSettings(
      accuracy: accuracy,
      forceLocationManager: true,
      intervalDuration: locationEvery,
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: "You're online",
        notificationText: customerMaySee
            ? 'TakeMyHelp Partner is sharing your location. Your customer can '
                  'see it while you travel to them. Go offline to stop.'
            : 'TakeMyHelp Partner is sharing your location. Go offline to stop.',
        notificationChannelName: 'Location sharing while online',
        setOngoing: true,
        // Without it a locked phone sleeps and positions arrive late, in a
        // bunch.
        enableWakeLock: true,
      ),
    ),
    TargetPlatform.iOS => AppleSettings(
      accuracy: accuracy,
      allowBackgroundLocationUpdates: true,
      showBackgroundLocationIndicator: true,
      pauseLocationUpdatesAutomatically: false,
    ),
    _ => const LocationSettings(accuracy: accuracy),
  };
}

GeoFix _fix(Position at) =>
    (latitude: at.latitude, longitude: at.longitude, accuracy: at.accuracy);

/// The phone's location. Every way of failing is an [AppException] with words
/// the worker can act on.
class LocationSource {
  const LocationSource();

  static const _notifications = MethodChannel('takemyhelp/notifications');

  /// Throws unless the location may be read. [ask] shows the permission
  /// question if it has not been answered.
  Future<void> access({required bool ask}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const AppException(
          locationUnavailable,
          'Turn on location to get job requests.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const AppException(
          locationDenied,
          "Location is blocked. Allow it in your phone's settings.",
        );
      }
      if (permission == LocationPermission.denied) {
        throw const AppException(
          locationDenied,
          'Location permission was not given.',
        );
      }
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException(
        locationUnavailable,
        'Could not get your location. Trying again.',
      );
    }
  }

  /// Whether the worker would see that sharing is on while the app is not on
  /// screen. Android needs notifications allowed for that.
  Future<bool> canShowBackgroundSharing({required bool ask}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      return await _notifications.invokeMethod<bool>('allowed', {'ask': ask}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<GeoFix> current() async {
    try {
      return _fix(
        await Geolocator.getCurrentPosition(locationSettings: _settings()),
      );
    } catch (_) {
      throw const AppException(
        locationUnavailable,
        'Could not get your location. Trying again.',
      );
    }
  }

  /// Positions that keep coming in the background, until cancelled.
  Stream<GeoFix> positions({bool customerMaySee = false}) =>
      Geolocator.getPositionStream(
        locationSettings: _backgroundSettings(customerMaySee: customerMaySee),
      ).map(_fix);
}

/// Replaced in tests where the phone itself is not what is tested.
final locationSourceProvider = Provider<LocationSource>(
  (ref) => const LocationSource(),
);
