/// Runtime configuration for the app.
///
/// Override at build/run time with:
/// `--dart-define=API_BASE_URL=https://staging.asfaloth.ebichu.cc`
abstract final class AppConfig {
  static const String appName = '吃法';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://asfaloth.ebichu.cc',
  );
}
