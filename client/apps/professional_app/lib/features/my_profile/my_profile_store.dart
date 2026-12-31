import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../shared/friendly_error.dart';
import '../../shared/offline_cache.dart';
import '../profile_ratings/data/profile_demo_data.dart' show Review;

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
    this.skillIds = const [],
    this.documentCount = 0,
    this.documents = const [],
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
      skillIds: [
        for (final s in (json['skills'] as List? ?? const <Object>[]))
          if (s is String && _objectId.hasMatch(s)) s,
      ],
      documentCount: (json['documents'] as List?)?.length ?? 0,
      documents: [
        for (final d in (json['documents'] as List? ?? const []).whereType<Map<String, dynamic>>())
          ProfileDocument.fromJson(d),
      ],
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

  /// The skill (category) ids themselves, to pre-select them in Edit profile.
  final List<String> skillIds;
  final int documentCount;

  /// KYC documents as the CoreCraft team recorded them (numbers come masked from the server).
  final List<ProfileDocument> documents;

  /// May this partner work (go online, start jobs)? The admin team's guide: only `active`
  /// partners get jobs. A missing status is not treated as blocked.
  bool get canWork => status == null || status == 'active';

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
        skillIds: skillIds,
        documentCount: documentCount,
        documents: documents,
      );

  /// "Murugan S" → "MS"
  String get initials =>
      name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();
}

enum MyProfileState { idle, loading, loaded, notRegistered, error }

/// Review state of one KYC document (admin panel: pending / approved / rejected).
enum DocumentStatus { pending, approved, rejected }

/// One KYC document from the partner's record: { docType, number, fileUrl, status }.
class ProfileDocument {
  const ProfileDocument({
    required this.type,
    this.number,
    this.status = DocumentStatus.pending,
    this.fileUrl,
    this.rejectReason,
  });

  factory ProfileDocument.fromJson(Map<String, dynamic> json) => ProfileDocument(
        type: (json['docType'] as String? ?? '').trim(),
        number: json['number'] as String?,
        fileUrl: (json['fileUrl'] as String?)?.trim().isEmpty ?? true ? null : (json['fileUrl'] as String).trim(),
        rejectReason: (json['rejectReason'] as String?)?.trim().isEmpty ?? true ? null : (json['rejectReason'] as String).trim(),
        status: switch ((json['status'] as String? ?? '').toLowerCase()) {
          'approved' || 'verified' => DocumentStatus.approved,
          'rejected' => DocumentStatus.rejected,
          _ => DocumentStatus.pending,
        },
      );

  /// As stored, e.g. "aadhaar", "pan".
  final String type;

  /// Masked by the server, e.g. "••••9012".
  final String? number;
  final DocumentStatus status;

  /// Full link to the photo/PDF (admin panel upload or the partner's own), or null.
  final String? fileUrl;

  /// Why the CoreCraft team did not accept it (admin panel's Reject), e.g. "not valid".
  /// The server clears it when the partner sends a new photo.
  final String? rejectReason;

  /// The reason to show: only while the document is still rejected.
  String? get shownRejectReason => status == DocumentStatus.rejected ? rejectReason : null;

  bool get hasFile => fileUrl != null;

  /// True for a PDF (shown as a file, not as a picture).
  bool get isPdf => fileUrl?.toLowerCase().endsWith('.pdf') ?? false;

  static const _names = {
    // The two types the admin panel uses today (checked in Compass, 24 Dec).
    'id_proof': 'Other ID proof', // same words as the admin panel
    'address_proof': 'Address proof',
    'aadhaar': 'Aadhaar card',
    'aadhar': 'Aadhaar card',
    'pan': 'PAN card',
    'photo': 'Profile photo',
    'driving_license': 'Driving licence',
    'driving_licence': 'Driving licence',
    'voter_id': 'Voter ID',
    'passport': 'Passport',
    'skill_certificate': 'Skill certificate',
    'certificate': 'Certificate',
    'police_verification': 'Police verification',
  };

  /// "aadhaar" → "Aadhaar card". Unknown types are tidied up: "gst_cert" → "Gst cert".
  String get title {
    final known = _names[type.toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_')];
    if (known != null) return known;
    final words = type.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    if (words.isEmpty) return 'Document';
    return words[0].toUpperCase() + words.substring(1);
  }
}

/// What the partner may do, from their record's status (admin team's guide: pending →
/// active, or rejected / suspended). Only [open] and [suspended] can use the app's tabs.
enum AccountAccess { checking, open, suspended, underReview, rejected, notRegistered }

/// Reviews customers gave the partner (GET /professional/profile/ratings).
/// Only reviews the CoreCraft team made visible are included.
class ProfileRatings {
  const ProfileRatings({required this.average, required this.count, required this.starCounts, required this.reviews});

  factory ProfileRatings.fromJson(Map<String, dynamic> json) {
    final counts = (json['starCounts'] as List? ?? const []).map((n) => (n as num).toInt()).toList();
    return ProfileRatings(
      average: (json['average'] as num? ?? 0).toDouble(),
      count: (json['count'] as num? ?? 0).toInt(),
      starCounts: counts.length == 5 ? counts : const [0, 0, 0, 0, 0],
      reviews: [
        for (final r in (json['reviews'] as List? ?? const []).whereType<Map<String, dynamic>>())
          Review(
            customer: r['customerName'] as String? ?? 'Customer',
            service: r['service'] as String? ?? 'Service',
            stars: (r['rating'] as num? ?? 0).round().clamp(0, 5),
            comment: r['comment'] as String? ?? '',
          ),
      ],
    );
  }

  final double average;
  final int count;

  /// Index 0 = 5 stars … index 4 = 1 star.
  final List<int> starCounts;
  final List<Review> reviews;
}

/// Loads GET /professional/me once after login and shares it with Home and Profile.
class MyProfileStore extends ChangeNotifier {
  MyProfileStore(this._dio);

  final Dio _dio;

  MyProfileState state = MyProfileState.idle;
  MyProfile? profile;
  String? errorMessage;

  /// Set when the phone is offline and the profile shown is the saved copy from this time.
  DateTime? savedAt;

  /// Whether the partner may use the app. If loading failed (e.g. offline) the app stays
  /// open: the server still refuses anything a partner isn't allowed to do.
  /// A failed reload keeps the last known status (a partner under review must not get the
  /// tabs just because a refresh failed).
  AccountAccess get access => switch (state) {
        MyProfileState.idle || MyProfileState.loading => AccountAccess.checking,
        MyProfileState.error => profile == null ? AccountAccess.open : _accessFor(profile!.status),
        MyProfileState.notRegistered => AccountAccess.notRegistered,
        MyProfileState.loaded => _accessFor(profile?.status),
      };

  static AccountAccess _accessFor(String? status) => switch (status) {
        'pending' => AccountAccess.underReview,
        'rejected' => AccountAccess.rejected,
        'suspended' => AccountAccess.suspended,
        _ => AccountAccess.open,
      };

  /// True when the last load brought fresh data (not an error, not the offline copy).
  bool get isFresh => (state == MyProfileState.loaded || state == MyProfileState.notRegistered) && savedAt == null;

  /// Real reviews; null until loaded (or if they could not be loaded).
  ProfileRatings? ratings;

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
      savedAt = OfflineCache.savedAt(res);
      state = profile == null ? MyProfileState.notRegistered : MyProfileState.loaded;
      errorMessage = null;
      if (profile != null) await _loadRatings();
    } on DioException catch (e) {
      state = MyProfileState.error;
      errorMessage = friendlyError(e, 'Could not load your profile. Please try again.');
    }
    notifyListeners();
  }

  /// Reviews are extra: if they fail, the profile still shows (with no reviews).
  Future<void> _loadRatings() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/professional/profile/ratings');
      final json = res.data?['data'] as Map<String, dynamic>?;
      ratings = json == null ? null : ProfileRatings.fromJson(json);
    } on DioException {
      ratings = null;
    }
  }

  /// Saves working days and hours (and the Online switch) from the Availability screen.
  /// [workingDays] like ["Mon", "Tue"], times like "09:00". Returns an error message, or null.
  Future<String?> saveAvailability({
    required bool isAvailable,
    required List<String> workingDays,
    required String workingFrom,
    required String workingTo,
  }) async {
    if (savingAvailability) return null;
    savingAvailability = true;
    notifyListeners();
    String? error;
    try {
      await _dio.put<Map<String, dynamic>>(
        '/professional/availability',
        data: {'isAvailable': isAvailable, 'workingDays': workingDays, 'workingFrom': workingFrom, 'workingTo': workingTo},
      );
    } on DioException catch (e) {
      error = _messageOf(e, 'Could not save your availability. Please try again.');
    }
    savingAvailability = false;
    if (error == null) {
      await load(force: true); // show what is now stored
    } else {
      notifyListeners();
    }
    return error;
  }

  /// The server's error text, the no-internet text, or [fallback] (never Dio's own text).
  static String _messageOf(DioException e, String fallback) => friendlyError(e, fallback);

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
      error = _messageOf(e, 'Could not change your status. Please try again.');
    }
    savingAvailability = false;
    notifyListeners();
    return error;
  }

  /// Forget the profile on logout so the next login loads fresh data.
  void clear() {
    state = MyProfileState.idle;
    profile = null;
    ratings = null;
    errorMessage = null;
    savedAt = null;
    notifyListeners();
  }
}
