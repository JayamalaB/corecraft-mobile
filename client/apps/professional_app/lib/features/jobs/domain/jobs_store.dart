import 'package:flutter/foundation.dart';

import '../data/jobs_demo_data.dart';
import 'job.dart';

/// Holds the partner's jobs and every change to them (accept, reject, status steps).
///
/// One instance for the whole app (see di.dart), so the Home, Jobs, Job and Earnings
/// screens always agree. TODO(phase-3): load from GET /professional/jobs and send each
/// change to the server (PATCH /professional/jobs/:id/status) instead of only memory.
class JobsStore extends ChangeNotifier {
  JobsStore({List<Job>? jobs}) : _jobs = jobs ?? demoJobs();

  final List<Job> _jobs;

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
    final job = byId(id);
    if (job == null) return;
    update(job);
    notifyListeners();
  }
}
