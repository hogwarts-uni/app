import 'package:flutter/foundation.dart';

/// API environments selectable from developer mode.
enum ApiEnvironment {
  local('Local', 'http://localhost:5173'),
  remote('Remote', 'https://asfaloth.ebichu.cc');

  const ApiEnvironment(this.label, this.baseUrl);

  final String label;
  final String baseUrl;
}

/// Runtime configuration for the app.
abstract final class AppConfig {
  static const String appName = '一口';

  /// Defaults to production (remote). Developer mode may switch it at runtime.
  static final ValueNotifier<ApiEnvironment> environment =
      ValueNotifier<ApiEnvironment>(ApiEnvironment.remote);

  static String get apiBaseUrl => environment.value.baseUrl;

  static void setEnvironment(ApiEnvironment value) {
    environment.value = value;
  }
}
