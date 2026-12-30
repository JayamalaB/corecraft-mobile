import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/jobs/data/job_from_api.dart';
import 'package:professional_app/features/jobs/domain/job.dart';
import 'package:professional_app/features/my_jobs/presentation/my_jobs_screen.dart';

/// A booking as GET /professional/jobs sends it.
Job _booking(String code, DateTime when, {String status = 'assigned', num paid = 0, num commission = 0}) => jobFromApi({
      'code': code,
      'status': status,
      'scheduledAt': when.toUtc().toIso8601String(),
      if (status == 'completed') 'completedAt': when.toUtc().toIso8601String(),
      'title': 'CCTV Camera Installation',
      'total': 500,
      'payment': {'paid': paid, 'commission': commission, 'refunded': 0},
    })!;

void main() {
  test('Upcoming jobs are grouped by day: Today, Tomorrow, then the date', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 0);
    final tomorrow = today.add(const Duration(days: 1));
    final later = today.add(const Duration(days: 3));
    final groups = groupJobsByDay([
      _booking('BK-1', today),
      _booking('BK-2', tomorrow),
      _booking('BK-3', tomorrow),
      _booking('BK-4', later),
    ]);
    expect(groups.map((g) => g.title).take(2), ['Today', 'Tomorrow']);
    expect(groups.map((g) => g.jobs.length), [1, 2, 1]);
  });

  test('Done jobs are grouped by month with what was earned; unpaid jobs count as 0', () {
    final groups = groupJobsByMonth([
      _booking('BK-1', DateTime(2026, 12, 24, 12), status: 'completed', paid: 225, commission: 34),
      _booking('BK-2', DateTime(2026, 12, 18, 12), status: 'completed', commission: 50), // customer has not paid
      _booking('BK-3', DateTime(2026, 11, 2, 12), status: 'completed', paid: 500, commission: 75),
    ]);
    expect(groups.map((g) => g.title), ['December 2026', 'November 2026']);
    expect(groups.first.jobs.length, 2);
    expect(groups.first.earned, 191);
    expect(groups.last.earned, 425);
  });

  test('An unpaid job never shows a minus earning', () {
    final job = _booking('BK-9', DateTime(2026, 12, 1), status: 'completed', commission: 50);
    expect(jobIsPaid(job), isFalse);
    expect(shownEarning(job), 0);
  });
}
