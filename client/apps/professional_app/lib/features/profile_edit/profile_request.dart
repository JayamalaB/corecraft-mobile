import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../shared/friendly_error.dart';

// Profile and skill changes wait for the CoreCraft team's approval (31 Dec). The partner
// sends a change request (server: /professional/profile-request, kept in the new
// `partnerrequests` collection); the real profile changes only when the admin approves.

enum ProfileRequestStatus { pending, approved, rejected, cancelled }

/// One changed field, ready to show: "Email: old → new". Skills come as names.
class ProfileChange {
  const ProfileChange({required this.field, required this.label, this.from, this.to});

  factory ProfileChange.fromJson(Map<String, dynamic> json) => ProfileChange(
        field: json['field'] as String? ?? '',
        label: json['label'] as String? ?? '',
        from: _text(json['from']),
        to: _text(json['to']),
      );

  final String field;
  final String label;

  /// Null when the field was empty.
  final String? from;
  final String? to;

  static String? _text(Object? v) {
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }
}

class ProfileRequest {
  const ProfileRequest({
    required this.id,
    required this.status,
    this.changes = const [],
    this.rejectReason,
    this.createdAt,
    this.reviewedAt,
  });

  factory ProfileRequest.fromJson(Map<String, dynamic> json) => ProfileRequest(
        id: json['id'] as String? ?? '',
        status: switch (json['status']) {
          'approved' => ProfileRequestStatus.approved,
          'rejected' => ProfileRequestStatus.rejected,
          'cancelled' => ProfileRequestStatus.cancelled,
          _ => ProfileRequestStatus.pending,
        },
        changes: [
          for (final c in (json['changes'] as List? ?? const <Object>[]).whereType<Map<String, dynamic>>())
            ProfileChange.fromJson(c),
        ],
        rejectReason: (json['rejectReason'] as String?)?.trim().isEmpty ?? true ? null : (json['rejectReason'] as String).trim(),
        createdAt: DateTime.tryParse('${json['createdAt']}')?.toLocal(),
        reviewedAt: DateTime.tryParse('${json['reviewedAt']}')?.toLocal(),
      );

  final String id;
  final ProfileRequestStatus status;
  final List<ProfileChange> changes;
  final String? rejectReason;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  bool get isWaiting => status == ProfileRequestStatus.pending;

  /// Show the result on Profile for a while after the team answered (then it's old news).
  bool shouldShowResult(DateTime now) {
    if (status != ProfileRequestStatus.approved && status != ProfileRequestStatus.rejected) return false;
    final at = reviewedAt;
    return at == null || now.difference(at) < const Duration(days: 7);
  }
}

enum ProfileRequestState { idle, loading, loaded, error }

/// The partner's latest change request, and sending / withdrawing one.
class ProfileRequestStore extends ChangeNotifier {
  ProfileRequestStore(this._dio);

  final Dio _dio;

  ProfileRequestState state = ProfileRequestState.idle;

  /// False until the server says editing is open (off on the live server until the admin
  /// team agrees). While false, the app keeps "please contact the CoreCraft team".
  bool enabled = false;
  ProfileRequest? request;

  /// True while sending or withdrawing.
  bool busy = false;

  bool get isFresh => state == ProfileRequestState.loaded;

  Future<void> load({bool force = false}) async {
    if (state == ProfileRequestState.loading) return;
    if (!force && state == ProfileRequestState.loaded) return;
    state = ProfileRequestState.loading;
    notifyListeners();
    try {
      final res = await _dio.get<Map<String, dynamic>>('/professional/profile-request');
      _read(res.data?['data'] as Map<String, dynamic>?);
      state = ProfileRequestState.loaded;
    } on DioException {
      // Not critical: Profile still shows; editing stays as it was.
      state = ProfileRequestState.error;
    }
    notifyListeners();
  }

  /// Sends the changed fields ({ "email": "...", "skills": [ids] }). Returns an error message, or null.
  Future<String?> send(Map<String, Object> changes) =>
      _write(() => _dio.post<Map<String, dynamic>>('/professional/profile-request', data: changes),
          'Could not send your changes. Please try again.');

  /// Withdraws the waiting request. Returns an error message, or null.
  Future<String?> cancel() => _write(() => _dio.delete<Map<String, dynamic>>('/professional/profile-request'),
      'Could not cancel your request. Please try again.');

  Future<String?> _write(Future<Response<Map<String, dynamic>>> Function() call, String fallback) async {
    if (busy) return null;
    busy = true;
    notifyListeners();
    String? error;
    try {
      final res = await call();
      _read(res.data?['data'] as Map<String, dynamic>?);
      state = ProfileRequestState.loaded;
    } on DioException catch (e) {
      error = friendlyError(e, fallback);
    }
    busy = false;
    notifyListeners();
    return error;
  }

  void _read(Map<String, dynamic>? data) {
    enabled = data?['enabled'] == true;
    final json = data?['request'] as Map<String, dynamic>?;
    request = json == null ? null : ProfileRequest.fromJson(json);
  }

  /// Forget everything on logout.
  void clear() {
    state = ProfileRequestState.idle;
    enabled = false;
    request = null;
    busy = false;
    notifyListeners();
  }
}
