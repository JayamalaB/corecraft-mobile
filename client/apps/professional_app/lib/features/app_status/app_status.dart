import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// This app's version. Keep it equal to `version:` in pubspec.yaml (the part before "+").
const String kAppVersion = '1.0.0';

/// Why the app cannot be used right now (from the admin panel's settings.app).
enum AppBlockReason { maintenance, updateRequired }

class AppBlock {
  const AppBlock(this.reason, {this.supportPhone, this.supportEmail, this.supportHours});

  final AppBlockReason reason;
  final String? supportPhone;
  final String? supportEmail;
  final String? supportHours;
}

/// "1.0.0" < "1.1.0" (numbers compared part by part; missing parts count as 0).
bool isOlderVersion(String version, String than) {
  List<int> parts(String v) => v.split('.').map((p) => int.tryParse(p.trim()) ?? 0).toList();
  final a = parts(version);
  final b = parts(than);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x < y;
  }
  return false;
}

/// Decides from GET /public/app-config `data.app` whether the app must be blocked.
/// Admin team's guide: maintenanceMode → maintenance screen; version below the minimum
/// and forceUpdate → block. The web build has no store version, so only maintenance applies.
AppBlock? blockFor(
  Map<String, dynamic>? app, {
  String version = kAppVersion,
  TargetPlatform? platform,
  bool isWeb = kIsWeb,
}) {
  if (app == null) return null;
  final support = app['support'] as Map<String, dynamic>? ?? const {};
  AppBlock block(AppBlockReason reason) => AppBlock(
        reason,
        supportPhone: support['phone'] as String?,
        supportEmail: support['email'] as String?,
        supportHours: support['hours'] as String?,
      );

  if (app['maintenanceMode'] == true) return block(AppBlockReason.maintenance);
  if (isWeb || app['forceUpdate'] != true) return null;
  final store = switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.android => app['android'],
    TargetPlatform.iOS => app['ios'],
    _ => null,
  };
  final min = store is Map ? store['min'] : null;
  if (min is String && isOlderVersion(version, min)) return block(AppBlockReason.updateRequired);
  return null;
}

/// Asks the server at start. Any problem (offline, slow server) never blocks the app.
Future<AppBlock?> checkAppStatus(Dio dio) async {
  try {
    final res = await dio
        .get<Map<String, dynamic>>('/public/app-config')
        .timeout(const Duration(seconds: 6));
    final data = res.data?['data'] as Map<String, dynamic>?;
    return blockFor(data?['app'] as Map<String, dynamic>?);
  } on Object {
    return null;
  }
}
