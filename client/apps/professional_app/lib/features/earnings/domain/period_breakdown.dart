import '../../jobs/domain/job.dart';

/// How one week's or month's earnings add up (admin team's money rule):
/// customers paid − refunds − CoreCraft commission = your earning.
class PeriodBreakdown {
  const PeriodBreakdown({
    required this.jobs,
    required this.customersPaid,
    required this.refunds,
    required this.commission,
    required this.earned,
    required this.unpaidJobs,
  });

  /// [completed] = the completed jobs of the period.
  factory PeriodBreakdown.of(List<Job> completed) {
    var paid = 0, refunds = 0, commission = 0, earned = 0, unpaid = 0;
    for (final job in completed) {
      // Demo jobs have no payment record: their whole amount counts as paid.
      paid += job.paidAmount ?? job.amount;
      refunds += job.refunded;
      commission += job.commission;
      earned += job.earning;
      if (job.paidAmount == 0) unpaid++;
    }
    return PeriodBreakdown(
      jobs: completed.length,
      customersPaid: paid,
      refunds: refunds,
      commission: commission,
      earned: earned,
      unpaidJobs: unpaid,
    );
  }

  final int jobs;
  final int customersPaid;
  final int refunds;
  final int commission;
  final int earned;

  /// Completed jobs the customer hasn't paid yet (they earn nothing until paid).
  final int unpaidJobs;
}
