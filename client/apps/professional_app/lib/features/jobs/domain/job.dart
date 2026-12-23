/// A job (a "case" in the server's words) as the partner app sees it.
///
/// The fields mirror what the server will send later from the cases collection, so the
/// demo data can be swapped for API data without touching the screens.
library;

/// Where a job is in its life. The order matters: the job screen walks through it.
enum JobStatus {
  /// Offered to this partner, waiting for Accept or Reject.
  requested,
  accepted,
  onTheWay,
  inProgress,
  completed,

  /// Rejected by this partner (kept so it disappears from every list).
  rejected;

  bool get isUpcoming => this == JobStatus.accepted;
  bool get isOngoing => this == JobStatus.onTheWay || this == JobStatus.inProgress;
}

enum PaymentMode {
  paidOnline('Paid online'),
  payAfterJob('Pay after job');

  const PaymentMode(this.label);
  final String label;
}

/// Whether the partner has received the money for a completed job.
enum PayoutStatus { paid, pending }

class ChecklistItem {
  ChecklistItem(this.label, {this.done = false});

  final String label;
  bool done;
}

class Job {
  Job({
    required this.id,
    required this.title,
    this.detail,
    required this.start,
    this.end,
    required this.area,
    required this.city,
    required this.distanceKm,
    required this.customerName,
    required this.customerType,
    required this.address,
    required this.customerPhone,
    required this.amount,
    required this.paymentMode,
    required this.status,
    this.commission = 0,
    this.paidAmount,
    this.refunded = 0,
    this.requirements = const {},
    this.sitePhotoLabels = const [],
    List<ChecklistItem>? checklist,
    List<String>? beforePhotos,
    List<String>? afterPhotos,
    this.respondBy,
    this.completedAt,
    this.payoutStatus,
  })  : checklist = checklist ?? [],
        beforePhotos = beforePhotos ?? [],
        afterPhotos = afterPhotos ?? [];

  /// Case number shown as "#CC1051".
  final String id;
  final String title;

  /// Short extra line after the case number, e.g. "4 cameras".
  final String? detail;
  final DateTime start;
  /// Null when only the start time is known (bookings from the admin panel).
  final DateTime? end;
  final String area;
  final String city;
  final int distanceKm;
  final String customerName;

  /// "Office", "Home", "Shop"…
  final String customerType;
  final String address;
  final String customerPhone;
  /// What the customer pays for the job.
  final int amount;

  /// CoreCraft's share of [amount].
  final int commission;

  /// Money received from the customer so far (real bookings); null for demo jobs.
  final int? paidAmount;

  /// Money given back to the customer.
  final int refunded;

  /// What the partner earns. Real bookings follow the admin team's rule:
  /// paid − refunds − commission (0 until the customer pays). Demo jobs: amount − commission.
  int get earning => paidAmount == null ? amount - commission : paidAmount! - refunded - commission;
  final PaymentMode paymentMode;
  JobStatus status;

  /// Requirements confirmed by the CoreCraft team ("Devices" → "2 fingerprint + face units").
  final Map<String, String> requirements;

  /// Site photos the customer shared, shown as labelled tiles for now.
  final List<String> sitePhotoLabels;
  final List<ChecklistItem> checklist;
  final List<String> beforePhotos;
  final List<String> afterPhotos;

  /// Deadline to accept a [JobStatus.requested] job.
  final DateTime? respondBy;
  DateTime? completedAt;
  PayoutStatus? payoutStatus;

  /// Reason picked when the partner rejected the job.
  String? rejectReason;

  bool get isChecklistDone => checklist.every((item) => item.done);
}
