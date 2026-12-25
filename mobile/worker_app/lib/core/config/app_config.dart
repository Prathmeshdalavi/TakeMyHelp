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

  /// Why [url] must not be used by a build for [env], or null when it is fine.
  /// Android's cleartext block does not reach Dart's own connections, so the app
  /// has to refuse plain HTTP itself: sign-in tokens travel on every request.
  /// The same goes for the `example.com` addresses shipped in env/*.json.
  static String? transportProblem(String env, String url) {
    if (env == 'dev') return null;
    if (!url.toLowerCase().startsWith('https://')) {
      return 'API_BASE_URL must use https in a $env build';
    }
    final host = Uri.tryParse(url)?.host ?? '';
    if (host == 'example.com' || host.endsWith('.example.com')) {
      return 'API_BASE_URL is still the placeholder: set the real $env address';
    }
    return null;
  }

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
