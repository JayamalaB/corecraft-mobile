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

  static const AppConfig dev = AppConfig(
    flavor: 'dev',
    apiBaseUrl: 'http://localhost:30016/api/v1',
    enableLogging: true,
  );

  static const AppConfig staging = AppConfig(
    flavor: 'staging',
    apiBaseUrl: 'https://corecraft.neuralarc.com/api/v1',
    enableLogging: true,
  );

  static const AppConfig prod = AppConfig(
    flavor: 'prod',
    apiBaseUrl: 'https://api.corecraft.in/api/v1',
    enableLogging: false,
  );

  @override
  String toString() =>
      'AppConfig(flavor: $flavor, apiBaseUrl: $apiBaseUrl, enableLogging: $enableLogging)';
}
