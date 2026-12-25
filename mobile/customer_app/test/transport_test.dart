import 'package:flutter_test/flutter_test.dart';
import 'package:customer_app/core/config/app_config.dart';

void main() {
  test('only a development build may use plain HTTP', () {
    const plain = 'http://api.invalid/api/v1';
    expect(AppConfig.transportProblem('dev', plain), isNull);
    expect(AppConfig.transportProblem('staging', plain), isNotNull);
    expect(AppConfig.transportProblem('prod', plain), isNotNull);
    expect(
      AppConfig.transportProblem('prod', 'https://api.invalid/api/v1'),
      isNull,
    );
  });

  test('a released build refuses the placeholder API address', () {
    for (final url in [
      'https://api.example.com/api/v1',
      'https://api-staging.example.com/api/v1',
      'https://EXAMPLE.com/api/v1',
    ]) {
      expect(AppConfig.transportProblem('prod', url), isNotNull, reason: url);
      expect(AppConfig.transportProblem('staging', url), isNotNull, reason: url);
    }
    expect(
      AppConfig.transportProblem('prod', 'https://api.notexample.com/api/v1'),
      isNull,
    );
  });
}
