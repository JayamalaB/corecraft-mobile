import '../domain/job.dart';

/// Turns one booking from GET /professional/jobs into the app's [Job].
///
/// Booking statuses come from the admin panel: pending, assigned, in_progress,
/// completed, cancelled. Returns null for bookings the partner should not see.
Job? jobFromApi(Map<String, dynamic> json) {
  final status = switch (json['status']) {
    'assigned' || 'pending' => JobStatus.accepted, // shown under Upcoming
    'in_progress' => JobStatus.inProgress,
    'completed' => JobStatus.completed,
    _ => null, // cancelled or unknown: hidden
  };
  final start = DateTime.tryParse(json['scheduledAt'] as String? ?? '')?.toLocal();
  if (status == null || start == null) return null;

  final payment = json['payment'] as Map<String, dynamic>?;
  final city = json['city'] as String? ?? '';
  final note = json['customerNote'] as String?;
  final completedAt = DateTime.tryParse(json['completedAt'] as String? ?? '')?.toLocal();
  final paidAmount = (payment?['paid'] as num? ?? 0).round();
  final paid = json['paymentStatus'] == 'paid' || paidAmount > 0;

  return Job(
    // The booking code ("BK1001") is what the admin panel shows; the id is the fallback.
    id: json['code'] as String? ?? json['id'] as String,
    title: json['title'] as String? ?? 'Service',
    start: start,
    area: city,
    city: city,
    distanceKm: 0,
    customerName: json['customerName'] as String? ?? 'Customer',
    customerType: 'Customer',
    address: json['address'] as String? ?? city,
    customerPhone: json['customerPhone'] as String? ?? '',
    amount: (json['total'] as num? ?? 0).round(),
    commission: (payment?['commission'] as num? ?? 0).round(),
    paidAmount: paidAmount,
    refunded: (payment?['refunded'] as num? ?? 0).round(),
    paymentMode: paid ? PaymentMode.paidOnline : PaymentMode.payAfterJob,
    status: status,
    requirements: {if (note != null) 'Customer note': note},
    completedAt: status == JobStatus.completed ? (completedAt ?? start) : null,
    payoutStatus: status == JobStatus.completed ? (paid ? PayoutStatus.paid : PayoutStatus.pending) : null,
  );
}
