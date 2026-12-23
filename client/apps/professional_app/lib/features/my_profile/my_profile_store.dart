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
  });

  factory MyProfile.fromJson(Map<String, dynamic> json) {
    // rating may be stored as a number (4.8) or as { average, count }.
    final rating = json['rating'];
    double? average;
    int? count;
    if (rating is num) {
      average = rating.toDouble();
    } else if (rating is Map) {
      average = (rating['average'] as num?)?.toDouble();
      count = (rating['count'] as num?)?.toInt();
    }
    final name = (json['name'] as String? ?? '').trim();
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
    );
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

  /// Forget the profile on logout so the next login loads fresh data.
  void clear() {
    state = MyProfileState.idle;
    profile = null;
    errorMessage = null;
    notifyListeners();
  }
}
