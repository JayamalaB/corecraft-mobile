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
/// [onApp] receives the admin panel's settings.app (e.g. to keep the support contact).
Future<AppBlock?> checkAppStatus(Dio dio, {void Function(Map<String, dynamic>? app)? onApp}) async {
  try {
    final app = await _fetchApp(dio);
    onApp?.call(app);
    return blockFor(app);
  } on Object {
    return null;
  }
}

Future<Map<String, dynamic>?> _fetchApp(Dio dio) async {
  final res = await dio.get<Map<String, dynamic>>('/public/app-config').timeout(const Duration(seconds: 6));
  final data = res.data?['data'] as Map<String, dynamic>?;
  return data?['app'] as Map<String, dynamic>?;
}

/// CoreCraft support contact, as set in the admin panel (settings.app).
class SupportContact {
  const SupportContact({this.phone, this.whatsapp, this.email, this.hours});

  factory SupportContact.fromApp(Map<String, dynamic>? app) {
    final s = app?['support'] as Map<String, dynamic>? ?? const {};
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return SupportContact(
      phone: text(s['phone']),
      // No separate WhatsApp number set → the support phone is used for WhatsApp too.
      whatsapp: text(s['whatsapp']) ?? text(s['phone']),
      email: text(s['email']),
      hours: text(s['hours']),
    );
  }

  final String? phone;
  final String? whatsapp;
  final String? email;
  final String? hours;

  bool get isEmpty => phone == null && whatsapp == null && email == null;
}

/// Keeps the support contact for the Help buttons (TL guide: "Easy help: Call or WhatsApp
/// support in one tap"). Filled at start; loaded again when Help opens if it is missing.
class SupportInfo extends ChangeNotifier {
  SupportInfo(this._dio);

  final Dio _dio;
  SupportContact? contact;
  bool loading = false;

  void setFromApp(Map<String, dynamic>? app) {
    if (app == null) return;
    contact = SupportContact.fromApp(app);
    notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (contact != null || loading) return;
    loading = true;
    notifyListeners();
    try {
      setFromApp(await _fetchApp(_dio));
    } on Object {
      // Offline: the Help sheet says so.
    }
    loading = false;
    notifyListeners();
  }
}
