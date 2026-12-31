import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../shared/friendly_error.dart';
import '../../shared/offline_cache.dart';

/// What the customer did with a partner's quote (admin panel: pending / approved / rejected).
enum QuoteAnswer { pending, approved, rejected }

/// The partner's own quote on an enquiry.
class MyQuote {
  const MyQuote({required this.amount, this.etaDays, this.message, this.answer = QuoteAnswer.pending, this.sentAt});

  factory MyQuote.fromJson(Map<String, dynamic> json) => MyQuote(
        amount: (json['amount'] as num? ?? 0).round(),
        etaDays: (json['etaDays'] as num?)?.toInt(),
        message: json['message'] as String?,
        answer: switch (json['customerStatus']) {
          'approved' => QuoteAnswer.approved,
          'rejected' => QuoteAnswer.rejected,
          _ => QuoteAnswer.pending,
        },
        sentAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal(),
      );

  final int amount;
  final int? etaDays;
  final String? message;
  final QuoteAnswer answer;
  final DateTime? sentAt;
}

/// A customer's request for a quote (admin guide: enquiries), from GET /professional/enquiries.
class Enquiry {
  const Enquiry({
    required this.id,
    required this.code,
    required this.title,
    this.description,
    this.service,
    this.city,
    required this.status,
    this.createdAt,
    this.mediaCount = 0,
    this.quoteCount = 0,
    this.myQuote,
  });

  factory Enquiry.fromJson(Map<String, dynamic> json) {
    final mine = json['myQuote'];
    return Enquiry(
      id: json['id'] as String,
      code: json['code'] as String? ?? '',
      title: json['title'] as String? ?? 'Enquiry',
      description: json['description'] as String?,
      service: json['service'] as String?,
      city: json['city'] as String?,
      status: json['status'] as String? ?? 'open',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal(),
      mediaCount: (json['mediaCount'] as num? ?? 0).toInt(),
      quoteCount: (json['quoteCount'] as num? ?? 0).toInt(),
      myQuote: mine is Map<String, dynamic> ? MyQuote.fromJson(mine) : null,
    );
  }

  final String id;

  /// "EN-00002", as the admin panel shows it.
  final String code;
  final String title;
  final String? description;
  final String? service;
  final String? city;

  /// open, quoted, accepted or closed.
  final String status;
  final DateTime? createdAt;
  final int mediaCount;

  /// How many quotes the customer has (from all partners).
  final int quoteCount;
  final MyQuote? myQuote;

  /// Still takes quotes (admin guide: open → quoted → accepted / closed).
  bool get isOpen => status == 'open' || status == 'quoted';

  /// The partner may fix their quote while the customer hasn't decided (decided 31 Dec).
  bool get canEditMyQuote => isOpen && myQuote != null && myQuote!.answer == QuoteAnswer.pending;
}

enum EnquiriesLoadState { idle, loading, loaded, error }

/// Customer enquiries this partner may quote for, and the ones they already quoted on.
class EnquiriesStore extends ChangeNotifier {
  EnquiriesStore(this._dio);

  final Dio _dio;

  EnquiriesLoadState state = EnquiriesLoadState.idle;
  List<Enquiry> enquiries = const [];

  /// False when the partner is not active or is offline (then only their own quotes show).
  bool canQuote = false;

  /// Set when the phone is offline and the list shown is the saved copy from this time.
  DateTime? savedAt;

  /// Simple text for the last loading error.
  String? errorMessage;

  /// True while a quote is being sent or changed.
  bool busy = false;

  /// Enquiries the partner hasn't quoted on yet.
  List<Enquiry> get newEnquiries => enquiries.where((e) => e.myQuote == null && e.isOpen).toList();

  /// Enquiries the partner already quoted on, newest first.
  List<Enquiry> get myQuotes => enquiries.where((e) => e.myQuote != null).toList();

  /// True when the last load brought fresh data (not an error, not the offline copy).
  bool get isFresh => state == EnquiriesLoadState.loaded && savedAt == null;

  Future<void> load({bool force = false}) async {
    if (state == EnquiriesLoadState.loading) return;
    if (!force && state == EnquiriesLoadState.loaded) return;
    state = EnquiriesLoadState.loading;
    notifyListeners();
    try {
      final res = await _dio.get<Map<String, dynamic>>('/professional/enquiries');
      _apply(res.data?['data'] as Map<String, dynamic>?);
      savedAt = OfflineCache.savedAt(res);
      errorMessage = null;
      state = EnquiriesLoadState.loaded;
    } on DioException catch (e) {
      // No partner profile → nothing to show.
      if (e.response?.statusCode == 404) {
        enquiries = const [];
        state = EnquiriesLoadState.loaded;
      } else {
        state = EnquiriesLoadState.error;
        errorMessage = friendlyError(e, 'Could not load enquiries. Please try again.');
      }
    }
    notifyListeners();
  }

  void _apply(Map<String, dynamic>? data) {
    enquiries = [
      for (final e in (data?['enquiries'] as List? ?? const []).whereType<Map<String, dynamic>>()) Enquiry.fromJson(e),
    ];
    canQuote = data?['canQuote'] == true;
  }

  /// Sends the partner's quote (one per enquiry). Returns an error message, or null when sent.
  Future<String?> sendQuote(String enquiryId, {required int amount, required int etaDays, String? message}) => _writeQuote(
        () => _dio.post<Map<String, dynamic>>('/professional/enquiries/$enquiryId/quote',
            data: _quoteBody(amount, etaDays, message)),
        'Could not send your quote. Please try again.',
      );

  /// Fixes the partner's quote while the customer hasn't decided. Returns an error message, or null.
  Future<String?> editQuote(String enquiryId, {required int amount, required int etaDays, String? message}) => _writeQuote(
        () => _dio.put<Map<String, dynamic>>('/professional/enquiries/$enquiryId/quote',
            data: _quoteBody(amount, etaDays, message)),
        'Could not change your quote. Please try again.',
      );

  static Map<String, Object> _quoteBody(int amount, int etaDays, String? message) => {
        'amount': amount,
        'etaDays': etaDays,
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      };

  Future<String?> _writeQuote(Future<Response<Map<String, dynamic>>> Function() call, String fallback) async {
    if (busy) return fallback;
    busy = true;
    notifyListeners();
    String? error;
    try {
      final res = await call();
      _apply(res.data?['data'] as Map<String, dynamic>?);
      savedAt = null;
      errorMessage = null;
      state = EnquiriesLoadState.loaded;
    } on DioException catch (e) {
      error = friendlyError(e, fallback);
      // The enquiry may have changed (already quoted, customer decided): show the latest.
      if (e.response?.statusCode == 409 || e.response?.statusCode == 404) {
        busy = false;
        await load(force: true);
      }
    }
    busy = false;
    notifyListeners();
    return error;
  }

  /// Forget everything on logout.
  void clear() {
    state = EnquiriesLoadState.idle;
    enquiries = const [];
    canQuote = false;
    savedAt = null;
    errorMessage = null;
    busy = false;
    notifyListeners();
  }
}
