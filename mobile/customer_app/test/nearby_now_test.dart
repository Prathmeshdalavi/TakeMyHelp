import 'dart:convert';
import 'dart:typed_data';

import 'package:customer_app/app/app_theme.dart';
import 'package:customer_app/core/errors/app_exception.dart';
import 'package:customer_app/core/location/location_service.dart';
import 'package:customer_app/core/network/backend.dart';
import 'package:customer_app/features/account/data/address_store.dart';
import 'package:customer_app/features/booking/data/nearby.dart';
import 'package:customer_app/features/booking/domain/booking.dart';
import 'package:customer_app/features/booking/presentation/nearby_now.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'live_support.dart';

class _Server implements HttpClientAdapter {
  bool serviceable = true;
  List<Map<String, Object?>> experts = [
    {'firstName': 'Meena', 'rating': 4.8, 'distanceMeters': 300},
    {'firstName': 'Sunita', 'rating': null, 'distanceMeters': 1200},
  ];
  int status = 200;
  final searches = <Map<String, dynamic>>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    searches.add(options.queryParameters);
    return ResponseBody.fromString(
      jsonEncode(
        status == 200
            ? {
                'success': true,
                'data': {
                  'radiusKm': 3.0,
                  'serviceable': serviceable,
                  'experts': experts,
                },
              }
            : {
                'success': false,
                'error': {'code': 'RATE_LIMITED', 'message': 'Slow down.'},
              },
      ),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Address _address(double? latitude, double? longitude) => Address(
  id: 'a1',
  label: 'Home',
  line1: '12 Lake View',
  line2: 'Kamothe',
  latitude: latitude,
  longitude: longitude,
);

final _selected = NotifierProvider<_Selected, Address>(_Selected.new);

class _Selected extends Notifier<Address> {
  @override
  Address build() => _address(19.03, 73.09);
  void move(Address a) => state = a;
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Server server, {
  Address? address,
  Future<GeoPoint> Function()? locate,
}) async {
  final dio = Dio(BaseOptions(baseUrl: 'http://server'))
    ..httpClientAdapter = server;
  final container = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(Backend(dio, MemoryTokens())),
      selectedAddressProvider.overrideWith((ref) => ref.watch(_selected)),
      currentLocationProvider.overrideWithValue(
        locate ?? () async => (latitude: 19.05, longitude: 73.07),
      ),
    ],
  );
  addTearDown(container.dispose);
  if (address != null) container.read(_selected.notifier).move(address);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: NearbyNow()),
      ),
    ),
  );
  await _settle(tester);
  return container;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('only real places are searched', () {
    expect(isPlace(19.03, 73.09), isTrue);
    expect(isPlace(0, 0), isFalse);
    expect(isPlace(null, 73), isFalse);
    expect(isPlace(double.nan, 73), isFalse);
    expect(isPlace(91, 73), isFalse);
    expect(isPlace(19, 181), isFalse);
  });

  testWidgets('lists who is near the selected address, once', (tester) async {
    final server = _Server();
    await _pump(tester, server);

    expect(server.searches, [
      {'latitude': 19.03, 'longitude': 73.09},
    ]);
    expect(find.text('Meena'), findsOneWidget);
    expect(find.text('★ 4.8  ·  within 300 m'), findsOneWidget);
    expect(find.text('within 1.2 km'), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(server.searches, hasLength(1));
  });

  testWidgets('outside the service area nobody is shown', (tester) async {
    await _pump(tester, _Server()..serviceable = false);

    expect(find.text('We do not serve this location yet.'), findsOneWidget);
    expect(find.text('Meena'), findsNothing);
  });

  testWidgets('says when nobody is free', (tester) async {
    await _pump(tester, _Server()..experts = []);

    expect(find.text('No helper is within 3 km right now.'), findsOneWidget);
  });

  testWidgets('shows the server\'s refusal and tries again when asked', (
    tester,
  ) async {
    final server = _Server()..status = 429;
    await _pump(tester, server);
    expect(find.text('Slow down.'), findsOneWidget);

    server.status = 200;
    await tester.tap(find.byTooltip('Refresh nearby helpers'));
    await _settle(tester);

    expect(find.text('Meena'), findsOneWidget);
  });

  testWidgets('searches again when the address moves', (tester) async {
    final server = _Server();
    final container = await _pump(tester, server);
    container.read(_selected.notifier).move(_address(19.10, 73.00));
    await _settle(tester);

    expect(server.searches.last, {'latitude': 19.10, 'longitude': 73.00});
  });

  testWidgets('an address without a location asks before using the phone', (
    tester,
  ) async {
    final server = _Server();
    var asked = 0;
    await _pump(
      tester,
      server,
      address: _address(null, null),
      locate: () async {
        asked++;
        return (latitude: 19.05, longitude: 73.07);
      },
    );
    expect(asked, 0);
    expect(server.searches, isEmpty);

    await tester.tap(find.text('Use my current location'));
    await _settle(tester);

    expect(server.searches.single, {'latitude': 19.05, 'longitude': 73.07});
  });

  testWidgets('a refused permission is explained and nothing is searched', (
    tester,
  ) async {
    final server = _Server();
    await _pump(
      tester,
      server,
      address: _address(null, null),
      locate: () async => throw const AppException(
        'LOCATION_UNAVAILABLE',
        'Location permission was not given.',
      ),
    );
    await tester.tap(find.text('Use my current location'));
    await _settle(tester);

    expect(find.text('Location permission was not given.'), findsOneWidget);
    expect(server.searches, isEmpty);
  });
}
