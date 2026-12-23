import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/jobs/domain/job.dart';
import 'package:professional_app/features/jobs/domain/jobs_store.dart';
import 'package:professional_app/features/jobs/presentation/job_format.dart';

Job _job(String id, JobStatus status, {PaymentMode payment = PaymentMode.paidOnline}) => Job(
      id: id,
      title: 'Test job',
      start: DateTime(2026, 12, 14, 14),
      end: DateTime(2026, 12, 14, 17),
      area: 'Area',
      city: 'City',
      distanceKm: 1,
      customerName: 'Customer',
      customerType: 'Home',
      address: 'Address',
      customerPhone: '+91 90000 00000',
      amount: 1000,
      paymentMode: payment,
      status: status,
      checklist: [ChecklistItem('Step 1'), ChecklistItem('Step 2')],
    );

void main() {
  group('JobsStore', () {
    test('accepting a request moves it to upcoming', () {
      final store = JobsStore(jobs: [_job('A', JobStatus.requested)]);
      expect(store.pendingRequest?.id, 'A');

      store.accept('A');

      expect(store.pendingRequest, isNull);
      expect(store.upcoming.map((j) => j.id), ['A']);
    });

    test('rejecting keeps the reason and removes the job from every list', () {
      final store = JobsStore(jobs: [_job('A', JobStatus.requested)]);

      store.reject('A', 'Too far from my area');

      expect(store.byId('A')!.rejectReason, 'Too far from my area');
      expect(store.pendingRequest, isNull);
      expect([...store.upcoming, ...store.ongoing, ...store.completed], isEmpty);
    });

    test('advance walks accepted → on the way → in progress → completed', () {
      final store = JobsStore(jobs: [_job('A', JobStatus.accepted)]);
      var notified = 0;
      store.addListener(() => notified++);

      store.advance('A');
      expect(store.byId('A')!.status, JobStatus.onTheWay);
      expect(store.ongoing, hasLength(1));

      store.advance('A');
      expect(store.byId('A')!.status, JobStatus.inProgress);

      store.advance('A');
      final job = store.byId('A')!;
      expect(job.status, JobStatus.completed);
      expect(job.completedAt, isNotNull);
      expect(store.completed, hasLength(1));
      expect(notified, 3);
    });

    test('online payments are pending after completion, cash is already received', () {
      final store = JobsStore(
        jobs: [
          _job('online', JobStatus.inProgress),
          _job('cash', JobStatus.inProgress, payment: PaymentMode.payAfterJob),
        ],
      );

      store
        ..advance('online')
        ..advance('cash');

      expect(store.byId('online')!.payoutStatus, PayoutStatus.pending);
      expect(store.byId('cash')!.payoutStatus, PayoutStatus.paid);
    });

    test('checklist and photos update the job', () {
      final store = JobsStore(jobs: [_job('A', JobStatus.inProgress)]);

      store
        ..toggleChecklistItem('A', 0)
        ..toggleChecklistItem('A', 1)
        ..addPhoto('A', after: true);

      final job = store.byId('A')!;
      expect(job.isChecklistDone, isTrue);
      expect(job.afterPhotos, ['After photo 1']);
    });

    test('unknown ids are ignored', () {
      final store = JobsStore(jobs: [_job('A', JobStatus.accepted)]);
      expect(() => store.advance('missing'), returnsNormally);
      expect(store.byId('missing'), isNull);
    });
  });

  group('JobFormat', () {
    test('formats days, times and countdowns', () {
      final start = DateTime(2026, 12, 14, 14);
      expect(JobFormat.day(start), 'Mon, 14 Dec');
      expect(JobFormat.timeRange(start, DateTime(2026, 12, 14, 17)), '2:00 to 5:00 PM');
      expect(JobFormat.timeRange(DateTime(2026, 12, 14, 11), DateTime(2026, 12, 14, 13)), '11:00 AM to 1:00 PM');
      expect(JobFormat.time(DateTime(2026, 12, 14, 0, 5)), '12:05 AM');
      expect(JobFormat.countdown(const Duration(minutes: 9, seconds: 42)), '09:42');
      expect(JobFormat.countdown(const Duration(seconds: -1)), '00:00');
    });
  });
}
