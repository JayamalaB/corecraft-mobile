import 'package:flutter/foundation.dart';

@immutable
class AppConfig {
  const AppConfig({
    required this.flavor,
    required this.apiBaseUrl,
    required this.enableLogging,
  });

  final String flavor;
  final String apiBaseUrl;
  final bool enableLogging;

  /// Optional override given at run time, so any build can point at any server:
  /// `flutter run --dart-define=API_BASE_URL=https://chat.neuralarc.com/api/v1`
  static const String _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');

  /// The CoreCraft API on the NeuralArc VPS (Apache forwards chat.neuralarc.com to it).
  static const String cloudApiBaseUrl = 'https://chat.neuralarc.com/api/v1';

  static const AppConfig dev = AppConfig(
    flavor: 'dev',
    // 10.0.2.2 is how the Android emulator reaches this computer;
    // in Chrome (web) the app runs on this computer, so it uses localhost.
    apiBaseUrl: _apiBaseUrlOverride != ''
        ? _apiBaseUrlOverride
        : (kIsWeb ? 'http://localhost:3000/api/v1' : 'http://10.0.2.2:3000/api/v1'),
    enableLogging: true,
  );

  static const AppConfig staging = AppConfig(
    flavor: 'staging',
    apiBaseUrl: _apiBaseUrlOverride != '' ? _apiBaseUrlOverride : cloudApiBaseUrl,
    enableLogging: true,
  );

  static const AppConfig prod = AppConfig(
    flavor: 'prod',
    // TODO(release): the final production address is still to be decided.
    apiBaseUrl: _apiBaseUrlOverride != '' ? _apiBaseUrlOverride : cloudApiBaseUrl,
    enableLogging: false,
  );

  @override
  String toString() =>
      'AppConfig(flavor: $flavor, apiBaseUrl: $apiBaseUrl, enableLogging: $enableLogging)';
}
