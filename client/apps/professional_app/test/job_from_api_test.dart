import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/jobs/data/job_from_api.dart';
import 'package:professional_app/features/jobs/domain/job.dart';
import 'package:professional_app/features/jobs/domain/jobs_store.dart';

/// A booking as GET /professional/jobs sends it (shape from the real shared DB).
Map<String, dynamic> booking(String status, {String code = 'BK1001', Map<String, dynamic>? payment}) => {
      'id': '6b19aa00aa00aa00aa00aa01',
      'code': code,
      'title': 'Biometric installation',
      'status': status,
      'scheduledAt': '2026-12-20T08:30:00.000Z',
      'completedAt': status == 'completed' ? '2026-12-20T11:00:00.000Z' : null,
      'city': 'Coimbatore',
      'address': '48, Cross Cut Road',
      'customerName': 'Arun Textiles',
      'customerPhone': '9843011223',
      'customerNote': 'Near entry',
      'total': 1416,
      'paymentStatus': 'paid',
      'payment': payment,
    };

Dio _fakeDio(List<Map<String, dynamic>> jobs) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          data: options.path.endsWith('/earnings')
              ? {
                  'data': {'earning': 1175, 'paidOut': 600, 'owed': 575},
                }
              : {
                  'data': {'jobs': jobs},
                },
        ),
      ),
    ),
  );

void main() {
  group('jobFromApi (admin panel booking → app job)', () {
    test('statuses map to the app tabs; cancelled is hidden', () {
      expect(jobFromApi(booking('assigned'))!.status, JobStatus.accepted);
      expect(jobFromApi(booking('in_progress'))!.status, JobStatus.inProgress);
      expect(jobFromApi(booking('completed'))!.status, JobStatus.completed);
      expect(jobFromApi(booking('cancelled')), isNull);
    });

    test('a completed booking: code, customer, earning after commission', () {
      final job = jobFromApi(booking('completed', payment: {'paid': 1416, 'refunded': 0, 'commission': 141, 'earning': 1275}))!;
      expect(job.id, 'BK1001');
      expect(job.customerName, 'Arun Textiles');
      expect(job.amount, 1416);
      expect(job.earning, 1275);
      expect(job.payoutStatus, PayoutStatus.paid);
      expect(job.completedAt, DateTime.parse('2026-12-20T11:00:00.000Z').toLocal());
      expect(job.end, isNull);
      expect(job.requirements, {'Customer note': 'Near entry'});
    });

    test('an unpaid completed booking earns nothing yet; refunds are subtracted', () {
      final unpaid = jobFromApi({...booking('completed'), 'paymentStatus': 'unpaid'})!;
      expect(unpaid.earning, 0);
      expect(unpaid.payoutStatus, PayoutStatus.pending);

      final refunded = jobFromApi(booking('completed', payment: {'paid': 1500, 'refunded': 100, 'commission': 225}))!;
      expect(refunded.earning, 1175);
    });
  });

  group('JobsStore (live)', () {
    test('loads real bookings and is read only', () async {
      final store = JobsStore(dio: _fakeDio([booking('assigned'), booking('completed', code: 'BK1002'), booking('cancelled', code: 'BK1003')]));
      expect(store.all, isEmpty); // no demo jobs in live mode
      await store.load();
      expect(store.state, JobsLoadState.loaded);
      expect(store.upcoming.map((j) => j.id), ['BK1001']);
      expect(store.completed.map((j) => j.id), ['BK1002']);
      expect(store.pendingRequest, isNull);
      expect(store.summary!.paidOut, 600);
      expect(store.summary!.owed, 575);

      store.advance('BK1001'); // ignored: status changes are not saved yet
      expect(store.byId('BK1001')!.status, JobStatus.accepted);
      expect(store.canChangeStatus, isFalse);
    });
  });
}
