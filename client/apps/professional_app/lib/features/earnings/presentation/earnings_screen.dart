import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/refresh.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../../shared/widgets/saved_data_banner.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_format.dart';
import '../domain/period_breakdown.dart';

enum _Range { week, month }

/// One bar of the chart.
class _Bar {
  const _Bar(this.label, this.amount, {this.isCurrent = false});

  final String label;
  final int amount;
  final bool isCurrent;
}

/// Earnings tab (mock page 10): week or month total, a bar chart, received vs pending,
/// and the list of paid jobs. Everything is worked out from the completed jobs.
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  _Range _range = _Range.week;

  /// Bottom list: completed jobs of the period, or every payout from CoreCraft.
  bool _showPayouts = false;

  /// 0 = this week/month, -1 = the one before, and so on.
  int _offset = 0;

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  /// First day of the selected period, and the day after its last day.
  (DateTime, DateTime) get _period {
    if (_range == _Range.week) {
      final monday = _today.subtract(Duration(days: _today.weekday - 1));
      final start = DateTime(monday.year, monday.month, monday.day + 7 * _offset);
      return (start, DateTime(start.year, start.month, start.day + 7));
    }
    final start = DateTime(_today.year, _today.month + _offset);
    return (start, DateTime(start.year, start.month + 1));
  }

  String _periodLabel(DateTime start, DateTime end) {
    if (_range == _Range.month) return '${JobFormat.months[start.month - 1]} ${start.year}';
    final last = end.subtract(const Duration(days: 1));
    return start.month == last.month
        ? '${start.day} to ${JobFormat.shortDay(last)}'
        : '${JobFormat.shortDay(start)} to ${JobFormat.shortDay(last)}';
  }

  List<_Bar> _bars(List<Job> jobs, DateTime start, DateTime end) {
    int sum(DateTime from, DateTime to) => jobs
        .where((j) => !j.completedAt!.isBefore(from) && j.completedAt!.isBefore(to))
        .fold(0, (total, j) => total + j.earning);

    if (_range == _Range.week) {
      return [
        for (var i = 0; i < 7; i++)
          _Bar(
            JobFormat.weekdays[i],
            sum(DateTime(start.year, start.month, start.day + i), DateTime(start.year, start.month, start.day + i + 1)),
            isCurrent: DateTime(start.year, start.month, start.day + i) == _today,
          ),
      ];
    }
    // Month: one bar per 7-day block (1–7, 8–14, …).
    final bars = <_Bar>[];
    for (var day = 1; DateTime(start.year, start.month, day).isBefore(end); day += 7) {
      final from = DateTime(start.year, start.month, day);
      final to = DateTime(start.year, start.month, day + 7).isAfter(end) ? end : DateTime(start.year, start.month, day + 7);
      final lastDay = to.subtract(const Duration(days: 1)).day;
      bars.add(
        _Bar(
          day == lastDay ? '$day' : '$day–$lastDay',
          sum(from, to),
          isCurrent: !_today.isBefore(from) && _today.isBefore(to),
        ),
      );
    }
    return bars;
  }

  @override
  Widget build(BuildContext context) {
    final store = getIt<JobsStore>();
    if (store.state == JobsLoadState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.load());
    }
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final (start, end) = _period;
        final jobs = store.completed
            .where((j) => !j.completedAt!.isBefore(start) && j.completedAt!.isBefore(end))
            .toList();
        final total = jobs.fold(0, (sum, j) => sum + j.earning);
        final received = jobs.where((j) => j.payoutStatus == PayoutStatus.paid).fold(0, (sum, j) => sum + j.earning);
        // Real data: all-time money from the server (payouts are not tied to single jobs).
        final summary = store.summary;

        return Scaffold(
          body: Column(
            children: [
              // Fixed: title, Week / Month, the period arrows and its total.
              _Header(
                range: _range,
                onRangeChanged: (range) => setState(() {
                  _range = range;
                  _offset = 0;
                }),
                periodLabel: _periodLabel(start, end),
                total: total,
                onPrevious: () => setState(() => _offset--),
                onNext: _offset < 0 ? () => setState(() => _offset++) : null,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => refreshOrTell(context, () => store.load(force: true), gotFresh: () => store.isFresh),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      // Same navy as the header, so it looks like one block until you scroll.
                      _ChartBand(bars: _bars(jobs, start, end)),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md + 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (store.savedAt != null) ...[
                              SavedDataBanner(savedAt: store.savedAt!, onRetry: () => store.load(force: true)),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (store.state == JobsLoadState.error) ...[
                              Text(
                                store.errorMessage ?? "Couldn't load your earnings.",
                                style: GoogleFonts.inter(fontSize: 14, color: AppColors.error),
                              ),
                              TextButton(onPressed: () => store.load(force: true), child: const Text('Try again')),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  child: summary != null
                                      ? _AmountCard(label: 'Paid out to you', amount: summary.paidOut, color: const Color(0xFF15803D))
                                      : _AmountCard(label: 'Received', amount: received, color: const Color(0xFF15803D)),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: summary != null
                                      ? _AmountCard(label: 'Still to be paid', amount: summary.owed, color: const Color(0xFFB45309))
                                      : _AmountCard(label: 'Pending', amount: total - received, color: const Color(0xFFB45309)),
                                ),
                              ],
                            ),
                            if (summary != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'All time · after CoreCraft commission and refunds',
                                style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary),
                              ),
                            ],
                            if (jobs.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.lg),
                              SectionTitle('This ${_range == _Range.week ? 'week' : 'month'} in detail'),
                              const SizedBox(height: AppSpacing.sm + 4),
                              _BreakdownCard(breakdown: PeriodBreakdown.of(jobs)),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                            const SectionTitle('Earnings history'),
                            const SizedBox(height: AppSpacing.sm + 4),
                            if (summary != null) ...[
                              SegmentedButton<bool>(
                                segments: [
                                  ButtonSegment(value: false, label: Text('Jobs (${jobs.length})'), icon: const Icon(Icons.work_outline)),
                                  ButtonSegment(
                                    value: true,
                                    label: Text('Payouts (${summary.payouts.length})'),
                                    icon: const Icon(Icons.account_balance_wallet_outlined),
                                  ),
                                ],
                                selected: {_showPayouts},
                                showSelectedIcon: false,
                                onSelectionChanged: (v) => setState(() => _showPayouts = v.first),
                              ),
                              const SizedBox(height: AppSpacing.sm + 4),
                            ],
                            if (summary != null && _showPayouts)
                              _PayoutList(payouts: summary.payouts, total: summary.paidOut)
                            else if (jobs.isEmpty)
                              PartnerCard(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Text(
                                  'No completed jobs in this ${_range == _Range.week ? 'week' : 'month'}.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textSecondary),
                                ),
                              )
                            else
                              PartnerCard(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < jobs.length; i++) ...[
                                      if (i > 0) const Divider(height: 1, color: AppColors.border),
                                      _HistoryRow(job: jobs[i], onTap: () => context.push('/job-execution/${jobs[i].id}')),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.range,
    required this.onRangeChanged,
    required this.periodLabel,
    required this.total,
    required this.onPrevious,
    required this.onNext,
  });

  final _Range range;
  final ValueChanged<_Range> onRangeChanged;
  final String periodLabel;
  final int total;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final white85 = Colors.white.withValues(alpha: 0.85);
    return Container(
      width: double.infinity,
      color: AppColors.secondary,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Earnings',
                  style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
              _RangeToggle(range: range, onChanged: onRangeChanged),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: Text(periodLabel, style: GoogleFonts.inter(fontSize: 14, color: white85))),
              _ArrowButton(icon: Icons.chevron_left, tooltip: 'Previous', onPressed: onPrevious),
              _ArrowButton(icon: Icons.chevron_right, tooltip: 'Next', onPressed: onNext),
            ],
          ),
          Text(
            formatRupees(total),
            style: GoogleFonts.poppins(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1),
          ),
        ],
      ),
    );
  }
}

/// The period's bar chart on a navy strip, first in the scrolling list.
class _ChartBand extends StatelessWidget {
  const _ChartBand({required this.bars});

  final List<_Bar> bars;

  @override
  Widget build(BuildContext context) {
    final maxAmount = bars.fold(0, (max, b) => b.amount > max ? b.amount : max);
    final white85 = Colors.white.withValues(alpha: 0.85);
    return Container(
      color: AppColors.secondary,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        children: [
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bars.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Tooltip(
                          message: formatRupees(bars[i].amount),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: bars[i].amount == 0 ? 4 : 4 + 76 * bars[i].amount / maxAmount,
                            decoration: BoxDecoration(
                              color: bars[i].amount == 0 ? Colors.white.withValues(alpha: 0.25) : AppColors.accent,
                              borderRadius: BorderRadius.circular(bars[i].amount == 0 ? 2 : 7),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          bars[i].label,
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: bars[i].isCurrent ? Colors.white : white85,
                            fontWeight: bars[i].isCurrent ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      color: Colors.white,
      disabledColor: Colors.white.withValues(alpha: 0.3),
      icon: Icon(icon),
    );
  }
}

/// White "Week | Month" pill switch on the blue header.
class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.range, required this.onChanged});

  final _Range range;
  final ValueChanged<_Range> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(_Range value, String label) {
      final selected = value == range;
      return GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 3),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.secondary : Colors.white,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [option(_Range.week, 'Week'), option(_Range.month, 'Month')],
      ),
    );
  }
}

class _AmountCard extends StatelessWidget {
  const _AmountCard({required this.label, required this.amount, required this.color});

  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return PartnerCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            formatRupees(amount),
            style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

/// Customers paid − refunds − commission = earned, for the selected week or month.
class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({required this.breakdown});

  final PeriodBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final b = breakdown;
    Widget line(String label, String value, {bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                    color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: bold ? 16 : 14.5,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  color: color ?? AppColors.textPrimary,
                ),
              ),
            ],
          ),
        );
    return PartnerCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line('Jobs completed', '${b.jobs}'),
          line('Customers paid', formatRupees(b.customersPaid)),
          if (b.refunds > 0) line('Refunds', '− ${formatRupees(b.refunds)}'),
          line('CoreCraft commission', '− ${formatRupees(b.commission)}'),
          const Divider(height: 14, color: AppColors.border),
          line('You earned', formatRupees(b.earned), bold: true, color: const Color(0xFF15803D)),
          if (b.unpaidJobs > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                '${b.unpaidJobs} ${b.unpaidJobs == 1 ? 'job is' : 'jobs are'} not paid by the customer yet, '
                'so not counted.',
                style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF8A4B00)),
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.job, required this.onTap});

  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paid = job.payoutStatus == PayoutStatus.paid;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    JobFormat.day(job.completedAt!),
                    style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  // Unpaid real bookings earn nothing yet: show the booking total instead.
                  formatRupees(paid || job.paidAmount == null ? job.earning : job.amount),
                  style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                PillTag(
                  label: paid ? 'Paid' : (job.paidAmount == null ? 'Pending' : 'Unpaid'),
                  fontSize: 12,
                  background: paid ? AppColors.successTint : AppColors.warningTint,
                  foreground: paid ? const Color(0xFF15803D) : const Color(0xFF8A4B00),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Every payout from the CoreCraft team (all time), newest first.
class _PayoutList extends StatelessWidget {
  const _PayoutList({required this.payouts, required this.total});

  final List<Payout> payouts;
  final int total;

  @override
  Widget build(BuildContext context) {
    if (payouts.isEmpty) {
      return PartnerCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(
          'No payouts yet. When the CoreCraft team sends you money, it shows here with the date and reference.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 14.5, height: 1.4, color: AppColors.textSecondary),
        ),
      );
    }
    return PartnerCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Row(
              children: [
                Expanded(child: Text('Total paid to you', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary))),
                Text(
                  formatRupees(total),
                  style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: const Color(0xFF15803D)),
                ),
              ],
            ),
          ),
          for (final p in payouts) ...[
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(color: AppColors.successTint, shape: BoxShape.circle),
                    child: const Icon(Icons.south_west, size: 20, color: Color(0xFF15803D)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.paidAt == null ? p.methodLabel : '${JobFormat.day(p.paidAt!)} ${p.paidAt!.year} · ${p.methodLabel}',
                          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                        ),
                        if (p.reference != null && p.reference!.trim().isNotEmpty)
                          Text(
                            'Ref ${p.reference}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupees(p.amount),
                    style: GoogleFonts.poppins(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
