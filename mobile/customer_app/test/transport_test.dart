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
}
