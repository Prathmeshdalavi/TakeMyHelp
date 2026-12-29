import 'package:customer_app/core/location/location_service.dart';
import 'package:customer_app/features/tracking/tracking_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takemyhelp_tracking/takemyhelp_tracking.dart';

/// Runs the app's real location reader against a stand-in for the phone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/geolocator');

  Future<Object?> read({
    bool on = true,
    int permission = 2, // while in use
    double accuracy = 20,
  }) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => switch (call.method) {
            'isLocationServiceEnabled' => on,
            'checkPermission' || 'requestPermission' => permission,
            'getCurrentPosition' => {
              'latitude': 19.03,
              'longitude': 73.02,
              'accuracy': accuracy,
              'timestamp': 0,
            },
            _ => null,
          },
        );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    try {
      return await myPosition(container.read(currentLocationProvider));
    } on TrackingLocationException catch (e) {
      return e.problem;
    }
  }

  test('a good reading', () async {
    final at = await read();
    expect(at, isA<LatLng>());
    expect((at! as LatLng).latitude, 19.03);
  });

  test('each way of failing is told apart', () async {
    expect(await read(on: false), TrackingLocationProblem.serviceOff);
    expect(await read(permission: 0), TrackingLocationProblem.denied);
    expect(await read(permission: 1), TrackingLocationProblem.blocked);
  });

  test("the app's 500 m limit applies", () async {
    expect(await read(accuracy: 500), isA<LatLng>());
    expect(await read(accuracy: 501), TrackingLocationProblem.unavailable);
  });
}
