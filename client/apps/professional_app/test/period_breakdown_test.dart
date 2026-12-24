import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/earnings/domain/period_breakdown.dart';
import 'package:professional_app/features/jobs/data/job_from_api.dart';
import 'package:professional_app/features/jobs/domain/job.dart';

/// A completed booking as GET /professional/jobs sends it.
Job _completed({required num total, Map<String, dynamic>? payment}) => jobFromApi({
      'code': 'BK-1',
      'status': 'completed',
      'scheduledAt': '2026-12-20T05:00:00.000Z',
      'completedAt': '2026-12-20T07:00:00.000Z',
      'total': total,
      'paymentStatus': payment == null ? 'unpaid' : 'paid',
      'payment': payment,
    })!;

void main() {
  test('customers paid − refunds − commission = earned; unpaid jobs counted apart', () {
    final b = PeriodBreakdown.of([
      _completed(total: 2000, payment: {'paid': 2000, 'refunded': 0, 'commission': 300}),
      _completed(total: 1500, payment: {'paid': 1500, 'refunded': 500, 'commission': 150}),
      _completed(total: 900), // customer hasn't paid
    ]);
    expect(b.jobs, 3);
    expect(b.customersPaid, 3500);
    expect(b.refunds, 500);
    expect(b.commission, 450);
    expect(b.earned, 2550); // 3500 − 500 − 450
    expect(b.unpaidJobs, 1);
  });

  test('an empty period is all zero', () {
    final b = PeriodBreakdown.of(const []);
    expect([b.jobs, b.customersPaid, b.earned, b.unpaidJobs], [0, 0, 0, 0]);
  });
}
