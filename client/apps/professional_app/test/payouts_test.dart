import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/jobs/domain/jobs_store.dart';

void main() {
  // Shape from GET /professional/earnings (the admin panel's payouts, newest first).
  test('reads payouts with method, reference and date', () {
    final summary = EarningsSummary.fromJson({
      'earning': 5954.82,
      'paidOut': 1000,
      'owed': 4954.82,
      'payouts': [
        {'amount': 1000, 'method': 'upi', 'reference': 'UTR4432', 'paidAt': '2026-12-20T06:30:00.000Z'},
        {'amount': 500, 'method': 'bank_transfer', 'reference': null, 'paidAt': null},
        {'amount': 200},
      ],
    });
    expect(summary.owed, 4955);
    expect(summary.payouts, hasLength(3));
    expect(summary.payouts.first.amount, 1000);
    expect(summary.payouts.first.reference, 'UTR4432');
    expect(summary.payouts.first.paidAt, isNotNull);
    expect(summary.payouts.map((p) => p.methodLabel), ['UPI', 'Bank transfer', 'Payout']);
  });

  test('older servers without payouts: empty list', () {
    expect(EarningsSummary.fromJson({'earning': 10, 'paidOut': 0, 'owed': 10}).payouts, isEmpty);
  });
}
