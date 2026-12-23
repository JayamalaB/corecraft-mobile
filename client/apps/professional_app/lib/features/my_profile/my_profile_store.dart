import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// The logged-in professional as stored in the database (created in the admin panel).
///
/// Field names follow the admin panel's `professionals` records — we read the database
/// as it is and never reshape it.
class MyProfile {
  const MyProfile({
    required this.name,
    required this.phone,
    this.email,
    this.city,
    this.status,
    this.isAvailable,
    this.experienceYears,
    this.rating,
    this.ratingCount,
    this.address,
    this.bio,
    this.workingDays = const [],
    this.workingFrom,
    this.workingTo,
    this.skills = const [],
    this.skillIdCount = 0,
    this.documentCount = 0,
  });

  factory MyProfile.fromJson(Map<String, dynamic> json) {
    // rating may be stored as a number (4.8) or as { average, count }.
    final rating = json['rating'];
    double? average;
    int? count;
    if (rating is num) {
      average = rating.toDouble();
    } else if (rating is Map) {
      // The admin panel stores { avg, count }.
      average = ((rating['avg'] ?? rating['average']) as num?)?.toDouble();
      count = (rating['count'] as num?)?.toInt();
    }
    final name = (json['name'] as String? ?? '').trim();
    var skills = _skillLabels(json['skills']);
    // The server looks up names for skill ids (they live in another collection).
    final resolved = (json['skillNames'] as List?)?.whereType<String>().toList() ?? const <String>[];
    if (resolved.isNotEmpty) {
      skills = (names: [...skills.names, ...resolved], ids: (skills.ids - resolved.length).clamp(0, skills.ids));
    }
    return MyProfile(
      name: name.isEmpty ? 'Partner' : name,
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String?,
      city: json['city'] as String?,
      status: json['status'] as String?,
      isAvailable: json['isAvailable'] as bool?,
      experienceYears: (json['experienceYears'] as num?)?.toInt(),
      rating: average,
      ratingCount: count,
      address: _nonEmpty(json['address']),
      bio: _nonEmpty(json['bio']),
      workingDays: _dayLabels(json['workingDays']),
      workingFrom: _nonEmpty(json['workingFrom']),
      workingTo: _nonEmpty(json['workingTo']),
      skills: skills.names,
      skillIdCount: skills.ids,
      documentCount: (json['documents'] as List?)?.length ?? 0,
    );
  }

  static String? _nonEmpty(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  static const _weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  /// workingDays may be ["Mon", ...], ["Monday", ...] or numbers (0 = Sunday, as in JavaScript).
  static List<String> _dayLabels(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final d in raw)
        if (d is num && d >= 0 && d < 7)
          _weekdays[d.toInt()]
        else if (d is String && d.length >= 3)
          d[0].toUpperCase() + d.substring(1, 3).toLowerCase(),
    ];
  }

  static final _objectId = RegExp(r'^[0-9a-fA-F]{24}$');

  /// skills may be names ("AC repair"), objects ({ name: ... }) or ids of another collection.
  /// Ids can't be shown as text yet, so we only count them.
  static ({List<String> names, int ids}) _skillLabels(Object? raw) {
    if (raw is! List) return (names: const <String>[], ids: 0);
    final names = <String>[];
    var ids = 0;
    for (final s in raw) {
      if (s is String && _objectId.hasMatch(s)) {
        ids++;
      } else if (s is String && s.trim().isNotEmpty) {
        names.add(s.trim());
      } else if (s is Map) {
        final label = s['name'] ?? s['title'] ?? s['label'];
        if (label is String && label.trim().isNotEmpty) {
          names.add(label.trim());
        } else {
          ids++;
        }
      }
    }
    return (names: names, ids: ids);
  }

  final String name;
  final String phone;
  final String? email;
  final String? city;

  /// e.g. "active" — as set by the admin panel.
  final String? status;
  final bool? isAvailable;
  final int? experienceYears;
  final double? rating;
  final int? ratingCount;
  final String? address;
  final String? bio;

  /// Short day names, e.g. ["Mon", "Tue", ...].
  final List<String> workingDays;

  /// "09:00" style times, as the admin panel stores them.
  final String? workingFrom;
  final String? workingTo;

  /// Skill names we can show as text.
  final List<String> skills;

  /// Skills stored only as ids (names live in another collection).
  final int skillIdCount;
  final int documentCount;

  /// "Mon – Sat · 09:00 – 18:00", or null when nothing is set.
  String? get workingSummary {
    final days = workingDays.isEmpty
        ? null
        : workingDays.length == 7
            ? 'Every day'
            : workingDays.join(', ');
    final hours = workingFrom != null && workingTo != null ? '$workingFrom – $workingTo' : null;
    if (days == null && hours == null) return null;
    return [days, hours].whereType<String>().join(' · ');
  }

  /// The same profile with a new Online/Offline value.
  MyProfile withAvailability(bool value) => MyProfile(
        name: name,
        phone: phone,
        email: email,
        city: city,
        status: status,
        isAvailable: value,
        experienceYears: experienceYears,
        rating: rating,
        ratingCount: ratingCount,
        address: address,
        bio: bio,
        workingDays: workingDays,
        workingFrom: workingFrom,
        workingTo: workingTo,
        skills: skills,
        skillIdCount: skillIdCount,
        documentCount: documentCount,
      );

  /// "Murugan S" → "MS"
  String get initials =>
      name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();
}

enum MyProfileState { idle, loading, loaded, notRegistered, error }

/// Loads GET /professional/me once after login and shares it with Home and Profile.
class MyProfileStore extends ChangeNotifier {
  MyProfileStore(this._dio);

  final Dio _dio;

  MyProfileState state = MyProfileState.idle;
  MyProfile? profile;
  String? errorMessage;

  Future<void> load({bool force = false}) async {
    if (state == MyProfileState.loading) return;
    if (!force && state == MyProfileState.loaded) return;
    state = MyProfileState.loading;
    notifyListeners();
    try {
      final res = await _dio.get<Map<String, dynamic>>('/professional/me');
      final data = res.data?['data'] as Map<String, dynamic>?;
      final json = data?['profile'] as Map<String, dynamic>?;
      profile = json == null ? null : MyProfile.fromJson(json);
      state = profile == null ? MyProfileState.notRegistered : MyProfileState.loaded;
      errorMessage = null;
    } on DioException catch (e) {
      state = MyProfileState.error;
      errorMessage = e.message ?? 'Could not load your profile';
    }
    notifyListeners();
  }

  /// True while the Online/Offline switch is being saved.
  bool savingAvailability = false;

  /// Saves the Online/Offline switch (PUT /professional/availability).
  /// The switch moves at once; if saving fails it moves back and the error is returned.
  Future<String?> setAvailable(bool value) async {
    final before = profile;
    if (before == null || savingAvailability) return null;
    profile = before.withAvailability(value);
    savingAvailability = true;
    notifyListeners();
    String? error;
    try {
      await _dio.put<Map<String, dynamic>>('/professional/availability', data: {'isAvailable': value});
    } on DioException catch (e) {
      profile = before;
      final body = e.response?.data;
      final errorJson = body is Map ? body['error'] : null;
      final message = errorJson is Map ? errorJson['message'] : null;
      error = message is String ? message : 'Could not change your status. Check your internet and try again.';
    }
    savingAvailability = false;
    notifyListeners();
    return error;
  }

  /// Forget the profile on logout so the next login loads fresh data.
  void clear() {
    state = MyProfileState.idle;
    profile = null;
    errorMessage = null;
    notifyListeners();
  }
}
