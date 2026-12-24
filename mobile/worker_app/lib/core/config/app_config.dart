/// Build-time configuration. Never put secrets here: the app binary is public.
/// Pass values with: flutter run --dart-define-from-file=env/dev.json
abstract final class AppConfig {
  static const env = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  /// 10.0.2.2 reaches the host machine from the Android emulator.
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  static bool get isProd => env == 'prod';

  /// MSG91 OTP widget. Both values are meant for the app; the MSG91 Auth Key is
  /// not one of them and lives only on the backend. Leave both empty to use the
  /// server's own codes.
  static const msg91WidgetId = String.fromEnvironment('MSG91_WIDGET_ID');
  static const msg91WidgetToken = String.fromEnvironment('MSG91_WIDGET_TOKEN');

  static bool get msg91Enabled =>
      msg91WidgetId.isNotEmpty && msg91WidgetToken.isNotEmpty;

  /// Keep in step with `version` in pubspec.yaml.
  static const version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.0',
  );
}
