import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/friendly_error.dart';
import '../../../shared/offline_cache.dart';
import '../data/job_from_api.dart';
import '../data/jobs_demo_data.dart';
import 'job.dart';

enum JobsLoadState { idle, loading, loaded, error }

/// All-time money for the partner (GET /professional/earnings), by the admin team's rule:
/// still owed = paid by customers − refunds − commission − payouts already made.
class EarningsSummary {
  const EarningsSummary({required this.earned, required this.paidOut, required this.owed, this.payouts = const []});

  factory EarningsSummary.fromJson(Map<String, dynamic> json) => EarningsSummary(
        earned: (json['earning'] as num? ?? 0).round(),
        paidOut: (json['paidOut'] as num? ?? 0).round(),
        owed: (json['owed'] as num? ?? 0).round(),
        payouts: [
          for (final p in (json['payouts'] as List? ?? const <Object>[]).whereType<Map<String, dynamic>>()) Payout.fromJson(p),
        ],
      );

  final int earned;
  final int paidOut;
  final int owed;

  /// Money the CoreCraft team sent to the partner, newest first (admin panel's `payouts`).
  final List<Payout> payouts;
}

/// One payment from CoreCraft to the partner: { amount, method, reference, paidAt }.
class Payout {
  const Payout({required this.amount, this.method, this.reference, this.paidAt});

  factory Payout.fromJson(Map<String, dynamic> json) => Payout(
        amount: (json['amount'] as num? ?? 0).round(),
        method: json['method'] as String?,
        reference: json['reference'] as String?,
        paidAt: DateTime.tryParse(json['paidAt'] as String? ?? '')?.toLocal(),
      );

  final int amount;

  /// "upi", "bank_transfer", "cash"… as typed in the admin panel.
  final String? method;
  final String? reference;
  final DateTime? paidAt;

  /// "upi" → "UPI", "bank_transfer" → "Bank transfer".
  String get methodLabel {
    final m = (method ?? '').trim();
    if (m.isEmpty) return 'Payout';
    if (m.toLowerCase() == 'upi') return 'UPI';
    if (m.toLowerCase() == 'neft' || m.toLowerCase() == 'imps') return m.toUpperCase();
    final words = m.replaceAll('_', ' ');
    return words[0].toUpperCase() + words.substring(1);
  }
}

/// Holds the partner's jobs and every change to them (accept, reject, status steps).
///
/// One instance for the whole app (see di.dart), so the Home, Jobs, Job and Earnings
/// screens always agree.
///
/// With a [Dio] it is **live**: jobs are the partner's real bookings from
/// GET /professional/jobs, and status changes are read only for now (the CoreCraft team
/// updates them in the admin panel). Without one it uses demo jobs (tests, UI work).
/// TODO(next): send status changes to the server once the accept/reject flow is agreed.
class JobsStore extends ChangeNotifier {
  JobsStore({List<Job>? jobs, Dio? dio})
      : _dio = dio,
        _jobs = jobs ?? (dio == null ? demoJobs() : <Job>[]);

  final Dio? _dio;
  final List<Job> _jobs;

  JobsLoadState state = JobsLoadState.idle;
  String? errorMessage;

  /// Set when the phone is offline and the jobs shown are the saved copy from this time.
  DateTime? savedAt;

  /// Real money totals; null for demo data or until loaded.
  EarningsSummary? summary;

  /// True when showing real bookings from the server.
  bool get isLive => _dio != null;

  /// Local (in-memory) changes: demo data only. Real jobs use [startJob] / [completeJob].
  bool get canChangeStatus => !isLive;

  /// The job whose status is being sent to the server (its button shows "Saving…").
  String? busyJobId;

  /// Real job: assigned → in progress. Returns an error message, or null when it worked.
  Future<String?> startJob(String id) => _sendStatus(id, 'in_progress');

  /// Real job: in progress → completed. Returns an error message, or null when it worked.
  Future<String?> completeJob(String id, {String? note}) => _sendStatus(id, 'completed', note: note);

  Future<String?> _sendStatus(String id, String status, {String? note}) async {
    final dio = _dio;
    if (dio == null || busyJobId != null) return null;
    busyJobId = id;
    notifyListeners();
    String? error;
    try {
      await dio.post<Map<String, dynamic>>(
        '/professional/jobs/${Uri.encodeComponent(id)}/status',
        data: {'status': status, if (note != null && note.trim().isNotEmpty) 'note': note.trim()},
      );
    } on DioException catch (e) {
      error = friendlyError(e, 'Could not update the job. Please try again.');
    }
    busyJobId = null;
    // Reload either way: on success to show the new status, on a conflict to show the admin's change.
    await load(force: true);
    return error;
  }

  /// Loads the partner's bookings (once, unless [force]).
  /// True when the last load brought fresh data (not an error, not the offline copy).
  bool get isFresh => state == JobsLoadState.loaded && savedAt == null;

  Future<void> load({bool force = false}) async {
    final dio = _dio;
    if (dio == null || state == JobsLoadState.loading) return;
    if (!force && state == JobsLoadState.loaded) return;
    state = JobsLoadState.loading;
    notifyListeners();
    try {
      final res = await dio.get<Map<String, dynamic>>('/professional/jobs');
      final money = await dio.get<Map<String, dynamic>>('/professional/earnings');
      final list = (res.data?['data'] as Map<String, dynamic>?)?['jobs'] as List? ?? const [];
      final moneyJson = money.data?['data'] as Map<String, dynamic>?;
      summary = moneyJson == null ? null : EarningsSummary.fromJson(moneyJson);
      savedAt = OfflineCache.savedAt(res);
      _jobs
        ..clear()
        ..addAll(list.whereType<Map<String, dynamic>>().map(jobFromApi).whereType<Job>());
      state = JobsLoadState.loaded;
      errorMessage = null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        // No partner profile for this number: simply no jobs.
        _jobs.clear();
        summary = null;
        state = JobsLoadState.loaded;
      } else {
        state = JobsLoadState.error;
        errorMessage = friendlyError(e, 'Could not load your jobs. Please try again.');
      }
    }
    notifyListeners();
  }

  /// Forget the jobs on logout so the next login loads fresh data.
  void clear() {
    if (!isLive) return;
    _jobs.clear();
    summary = null;
    savedAt = null;
    state = JobsLoadState.idle;
    errorMessage = null;
    notifyListeners();
  }

  List<Job> get all => List.unmodifiable(_jobs);

  Job? byId(String id) {
    for (final job in _jobs) {
      if (job.id == id) return job;
    }
    return null;
  }

  /// The open job offer, if any (shown on Home and on the Job request screen).
  Job? get pendingRequest {
    for (final job in _jobs) {
      if (job.status == JobStatus.requested) return job;
    }
    return null;
  }

  List<Job> get upcoming => _sorted(_jobs.where((j) => j.status.isUpcoming));
  List<Job> get ongoing => _sorted(_jobs.where((j) => j.status.isOngoing));

  /// Newest first.
  List<Job> get completed =>
      _jobs.where((j) => j.status == JobStatus.completed).toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

  List<Job> _sorted(Iterable<Job> jobs) => jobs.toList()..sort((a, b) => a.start.compareTo(b.start));

  void accept(String id) => _change(id, (job) => job.status = JobStatus.accepted);

  void reject(String id, String reason) => _change(id, (job) {
        job.status = JobStatus.rejected;
        job.rejectReason = reason;
      });

  /// Moves the job one step: accepted → on the way → in progress → completed.
  void advance(String id) => _change(id, (job) {
        switch (job.status) {
          case JobStatus.accepted:
            job.status = JobStatus.onTheWay;
          case JobStatus.onTheWay:
            job.status = JobStatus.inProgress;
          case JobStatus.inProgress:
            job
              ..status = JobStatus.completed
              ..completedAt = DateTime.now()
              // Online payments are settled by CoreCraft later; cash is already in hand.
              ..payoutStatus = job.paymentMode == PaymentMode.payAfterJob ? PayoutStatus.paid : PayoutStatus.pending;
          case JobStatus.requested:
          case JobStatus.completed:
          case JobStatus.rejected:
            break;
        }
      });

  void toggleChecklistItem(String id, int index) =>
      _change(id, (job) => job.checklist[index].done = !job.checklist[index].done);

  /// TODO(phase-3): real photo upload (image_picker + POST /uploads). For now a labelled tile.
  void addPhoto(String id, {required bool after}) => _change(id, (job) {
        final list = after ? job.afterPhotos : job.beforePhotos;
        list.add('${after ? 'After' : 'Before'} photo ${list.length + 1}');
      });

  void _change(String id, void Function(Job job) update) {
    if (!canChangeStatus) return;
    final job = byId(id);
    if (job == null) return;
    update(job);
    notifyListeners();
  }
}
