import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friendly_error.dart';

/// TL team's UI/UX guide: "Works on low networks: recent data is saved, with a retry option".
///
/// Keeps the last good answer of the partner's main screens on the phone. When the phone
/// is offline, the saved answer is returned instead of an error, with
/// `response.extra['savedAt']` set — the screens then say "Showing saved data".
///
/// Only reads (GET) of [cachedPaths] are kept. Everything is deleted on logout and on a
/// new login ([clear]), so one partner never sees another partner's data.
class OfflineCache extends Interceptor {
  OfflineCache({Future<SharedPreferences> Function()? prefs}) : _prefs = prefs ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _prefs;

  static const cachedPaths = {
    '/professional/me',
    '/professional/jobs',
    '/professional/earnings',
    '/professional/profile/ratings',
    '/professional/enquiries',
  };
  static const _prefix = 'cc_offline:';

  bool _keeps(RequestOptions o) => o.method == 'GET' && cachedPaths.contains(o.path);

  @override
  Future<void> onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) async {
    final o = response.requestOptions;
    if (_keeps(o) && response.statusCode == 200 && response.data != null) {
      try {
        final saved = jsonEncode({'at': DateTime.now().toIso8601String(), 'data': response.data});
        await (await _prefs()).setString('$_prefix${o.path}', saved);
      } on Object {
        // Saving is only a help; never break the real answer.
      }
    }
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final o = err.requestOptions;
    if (_keeps(o) && isNoInternet(err)) {
      try {
        final raw = (await _prefs()).getString('$_prefix${o.path}');
        if (raw != null) {
          final saved = jsonDecode(raw) as Map<String, dynamic>;
          return handler.resolve(
            Response<dynamic>(
              requestOptions: o,
              statusCode: 200,
              data: saved['data'],
              extra: {'savedAt': saved['at']},
            ),
          );
        }
      } on Object {
        // A broken saved copy is ignored; the screen shows the normal error.
      }
    }
    handler.next(err);
  }

  /// When [response] came from the phone's saved copy: the time it was saved; else null.
  static DateTime? savedAt(Response<dynamic> response) {
    final at = response.extra['savedAt'];
    return at is String ? DateTime.tryParse(at)?.toLocal() : null;
  }

  /// Deletes every saved answer (logout, new login).
  static Future<void> clear({Future<SharedPreferences> Function()? prefs}) async {
    try {
      final p = await (prefs ?? SharedPreferences.getInstance)();
      for (final key in p.getKeys().where((k) => k.startsWith(_prefix)).toList()) {
        await p.remove(key);
      }
    } on Object {
      // Nothing saved, or storage not available.
    }
  }
}
