import 'package:takemyhelp_maps_host/takemyhelp_maps_host.dart';
import 'package:test/test.dart';

void main() {
  group('AllowlistedMapsHostApi', () {
    test('passes an allowed read to the app client and returns its data', () async {
      String? seen;
      final api = AllowlistedMapsHostApi(
        allowedPaths: ['/zones/check'],
        get: (path, query) async {
          seen = '$path ${query?['latitude']}';
          return {'serviceable': true};
        },
      );
      expect(await api.get('/zones/check', query: {'latitude': 19.0}), {
        'serviceable': true,
      });
      expect(seen, '/zones/check 19.0');
    });

    for (final path in [
      '/users/me/addresses',
      '/auth/refresh',
      '/zones/check/../admin',
      'https://evil.example/x',
    ]) {
      test('refuses $path without calling the app client', () async {
        var called = false;
        final api = AllowlistedMapsHostApi(
          allowedPaths: ['/zones/check'],
          get: (path, query) async {
            called = true;
            return null;
          },
        );
        await expectLater(
          api.get(path),
          throwsA(
            isA<MapsApiException>().having(
              (e) => e.code,
              'code',
              'PATH_NOT_ALLOWED',
            ),
          ),
        );
        expect(called, isFalse);
      });
    }

    test('hides unknown failures behind a generic error', () async {
      final api = AllowlistedMapsHostApi(
        allowedPaths: ['/zones/check'],
        get: (path, query) async => throw StateError('secret internals'),
      );
      await expectLater(
        api.get('/zones/check'),
        throwsA(
          isA<MapsApiException>()
              .having((e) => e.code, 'code', 'UNKNOWN')
              .having((e) => e.message, 'message', isNot(contains('secret'))),
        ),
      );
    });

    test('uses the app error shaper when it knows the error', () async {
      final api = AllowlistedMapsHostApi(
        allowedPaths: ['/zones/check'],
        get: (path, query) async => throw const FormatException('x'),
        shapeError: (e) => const MapsApiException(400, 'VALIDATION_FAILED', 'Bad input.'),
      );
      await expectLater(
        api.get('/zones/check'),
        throwsA(isA<MapsApiException>().having((e) => e.code, 'code', 'VALIDATION_FAILED')),
      );
    });

    test('offers nothing but get', () {
      final MapsHostApi api = AllowlistedMapsHostApi(
        allowedPaths: const [],
        get: (p, q) async => null,
      );
      expect(api, isA<MapsHostApi>());
    });
  });

  group('LatLng', () {
    test('accepts real places', () {
      expect(const LatLng(19.033, 73.0297).isValid, isTrue);
    });
    test('rejects out of range, non-finite and the no-fix point', () {
      expect(const LatLng(91, 10).isValid, isFalse);
      expect(const LatLng(10, 181).isValid, isFalse);
      expect(const LatLng(double.nan, 10).isValid, isFalse);
      expect(const LatLng(0, 0).isValid, isFalse);
    });
  });
}
