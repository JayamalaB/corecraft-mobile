import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../shared/friendly_error.dart';

/// Days in the admin panel's format, Monday first.
const kWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// One skill (a category in the admin panel) the partner can pick.
class JoinSkill {
  const JoinSkill(this.id, this.name);
  final String id;
  final String name;
}

/// One kind of ID document ("aadhaar" → "Aadhaar card").
class JoinDocumentType {
  const JoinDocumentType(this.type, this.label);
  final String type;
  final String label;
}

/// What the join form offers, from GET /professional/join-options (the admin panel's lists).
class JoinOptions {
  const JoinOptions({required this.skills, required this.cities, required this.documentTypes});

  factory JoinOptions.fromJson(Map<String, dynamic> json) => JoinOptions(
        skills: [
          for (final s in (json['skills'] as List? ?? const <Object>[]).whereType<Map<String, dynamic>>())
            JoinSkill(s['id'] as String, s['name'] as String),
        ],
        cities: (json['cities'] as List? ?? const <Object>[]).whereType<String>().toList(),
        documentTypes: [
          for (final d in (json['documentTypes'] as List? ?? const <Object>[]).whereType<Map<String, dynamic>>())
            JoinDocumentType(d['type'] as String, d['label'] as String),
        ],
      );

  final List<JoinSkill> skills;
  final List<String> cities;
  final List<JoinDocumentType> documentTypes;
}

/// One ID document the partner adds: type + number (the file upload comes later).
class JoinDocument {
  JoinDocument({required this.type, this.number = ''});
  String type;
  String number;
}

enum JoinStage { loading, ready, loadFailed, submitting, done }

/// The 2-step join form and its calls to the server.
///
/// Fields are exactly the admin panel's "Edit Professional" fields. The phone is the one
/// the partner logged in with (the server takes it from the login), and status, rating and
/// company are set by the server — the app can never send them.
class JoinStore extends ChangeNotifier {
  JoinStore(this._dio);

  final Dio _dio;

  JoinStage stage = JoinStage.loading;
  JoinOptions? options;

  /// Shown under the form (or on the "could not load" view). Null when all is fine.
  String? errorMessage;

  /// True when the server says this number already has a partner account (409).
  bool alreadyRegistered = false;

  // Step 1: about you
  String name = '';
  String email = '';
  String? city;
  int experienceYears = 0;
  final Set<String> skillIds = {};
  String bio = '';

  // Step 2: work hours and ID
  final Set<String> workingDays = {'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'};
  String workingFrom = '09:00';
  String workingTo = '18:00';
  final List<JoinDocument> documents = [];

  void update(VoidCallback change) {
    change();
    errorMessage = null;
    notifyListeners();
  }

  Future<void> loadOptions() async {
    stage = JoinStage.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final res = await _dio.get<Map<String, dynamic>>('/professional/join-options');
      options = JoinOptions.fromJson(res.data?['data'] as Map<String, dynamic>? ?? const {});
      if (documents.isEmpty && options!.documentTypes.isNotEmpty) {
        documents.add(JoinDocument(type: options!.documentTypes.first.type));
      }
      stage = JoinStage.ready;
    } on DioException catch (e) {
      stage = JoinStage.loadFailed;
      errorMessage = friendlyError(e, 'Could not open the join form. Please try again.');
    }
    notifyListeners();
  }

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// What is still missing on step 1, or null when it can go to step 2.
  String? get aboutYouProblem {
    if (name.trim().length < 2) return 'Enter your full name';
    if (email.trim().isNotEmpty && !_email.hasMatch(email.trim())) return 'Enter a valid email, or leave it empty';
    if (city == null) return 'Pick your city';
    if (skillIds.isEmpty) return 'Pick at least one skill';
    return null;
  }

  /// What is still missing on step 2, or null when it can be sent.
  String? get workAndIdProblem {
    if (workingDays.isEmpty) return 'Pick at least one working day';
    if (workingFrom.compareTo(workingTo) >= 0) return '"From" must be before "Until"';
    if (documents.isEmpty) return 'Add at least one ID document';
    if (documents.any((d) => d.number.trim().length < 3)) return 'Enter the number of each document';
    if (documents.map((d) => d.type).toSet().length != documents.length) {
      return 'Each document type can be added only once';
    }
    return null;
  }

  /// The body of POST /professional/register.
  Map<String, Object> toJson() => {
        'name': name.trim(),
        if (email.trim().isNotEmpty) 'email': email.trim(),
        'city': city ?? '',
        'experienceYears': experienceYears,
        'skills': skillIds.toList(),
        if (bio.trim().isNotEmpty) 'bio': bio.trim(),
        'workingDays': [for (final d in kWeekdays) if (workingDays.contains(d)) d],
        'workingFrom': workingFrom,
        'workingTo': workingTo,
        'documents': [
          for (final d in documents) {'docType': d.type, 'number': d.number.trim()},
        ],
      };

  /// Sends the form. True when the record was created (it now waits for approval).
  Future<bool> submit() async {
    final problem = aboutYouProblem ?? workAndIdProblem;
    if (problem != null) {
      errorMessage = problem;
      notifyListeners();
      return false;
    }
    stage = JoinStage.submitting;
    errorMessage = null;
    notifyListeners();
    try {
      await _dio.post<Map<String, dynamic>>('/professional/register', data: toJson());
      stage = JoinStage.done;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      stage = JoinStage.ready;
      alreadyRegistered = e.response?.statusCode == 409;
      errorMessage = friendlyError(e, 'Could not send your details. Please try again.');
      notifyListeners();
      return false;
    }
  }
}
