class AppConstants {
  AppConstants._();

  static const String appName = 'CoreCraft';
  static const String partnerAppName = 'CoreCraft Partner';
  static const String appTagline = 'Trust is our Core';

  // API path segments
  static const String customerPath = '/customer';
  static const String professionalPath = '/professional';
  static const String authRefreshPath = '/auth/refresh';

  // SharedPreferences keys
  static const String prefThemeMode = 'theme_mode';
  static const String prefOnboardingDone = 'onboarding_done';

  // Timeouts
  static const Duration networkTimeout = Duration(seconds: 30);

  // Pagination
  static const int defaultPageSize = 20;
}
