import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_format.dart';
import '../../jobs/presentation/reject_reason_sheet.dart';

/// A job offered to the partner (mock page 7): details, confirmed requirements, quote,
/// and Accept / Reject before the timer runs out.
class JobRequestScreen extends StatefulWidget {
  const JobRequestScreen({super.key, required this.jobId});

  final String jobId;

  @override
  State<JobRequestScreen> createState() => _JobRequestScreenState();
}

class _JobRequestScreenState extends State<JobRequestScreen> {
  final JobsStore _store = getIt<JobsStore>();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _close() => context.canPop() ? context.pop() : context.go('/dashboard');

  void _accept(Job job) {
    _store.accept(job.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Job accepted. It is now in your upcoming jobs.')),
    );
    context.go('/my-jobs');
  }

  Future<void> _reject(Job job) async {
    final reason = await showRejectReasonSheet(context);
    if (reason == null || !mounted) return;
    _store.reject(job.id, reason);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Job rejected.')));
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final job = _store.byId(widget.jobId);
    if (job == null || job.status != JobStatus.requested) {
      return Scaffold(
        body: Column(
          children: [
            StepHeader(title: 'Job request', onBack: _close),
            const Expanded(
              child: EmptyView(
                title: 'This request is no longer open',
                message: 'It was accepted, rejected or has expired.',
                icon: Icons.work_off_outlined,
              ),
            ),
          ],
        ),
      );
    }

    final left = job.respondBy!.difference(DateTime.now());
    final expired = left.isNegative;
    return Scaffold(
      body: Column(
        children: [
          StepHeader(
            title: 'Job request',
            subtitle: '#${job.id}',
            onBack: _close,
            trailing: PillTag(
              label: expired ? 'Expired' : '${JobFormat.countdown(left)} left',
              fontSize: 14,
              background: expired ? Colors.white.withValues(alpha: 0.25) : AppColors.accent,
              foreground: expired ? Colors.white : AppColors.primary,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              children: [
                PartnerCard(
                  padding: const EdgeInsets.all(AppSpacing.md + 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _IconLine(
                        icon: Icons.calendar_today_outlined,
                        text: '${JobFormat.day(job.start)} · ${JobFormat.timeRange(job.start, job.end)}',
                      ),
                      _IconLine(
                        icon: Icons.location_on_outlined,
                        text: '${job.area}, ${job.city} · ${job.distanceKm} km away',
                      ),
                      _IconLine(icon: Icons.person_outline, text: '${job.customerName} · ${job.customerType}'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (job.requirements.isNotEmpty) ...[
                  PartnerCard(
                    padding: const EdgeInsets.all(AppSpacing.md + 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Confirmed requirements',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const PillTag(
                              label: 'By CoreCraft',
                              fontSize: 12,
                              background: AppColors.successTint,
                              foreground: Color(0xFF15803D),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final entry in job.requirements.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry.key, style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textSecondary)),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Text(
                                    entry.value,
                                    textAlign: TextAlign.right,
                                    style: GoogleFonts.inter(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (job.sitePhotoLabels.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm + 4),
                          Wrap(
                            spacing: AppSpacing.sm + 2,
                            runSpacing: AppSpacing.sm + 2,
                            children: [for (final label in job.sitePhotoLabels) _PhotoTile(label: label)],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                PartnerCard(
                  padding: const EdgeInsets.all(AppSpacing.md + 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Approved quotation',
                              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                            ),
                            Text(
                              formatRupees(job.amount),
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        job.paymentMode == PaymentMode.paidOnline ? 'Customer pays\nonline' : 'Collect after\nthe job',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          BottomActionBar(
            child: Row(
              children: [
                SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: () => _reject(job),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
                      // The app theme makes outlined buttons full-width; inside a Row that
                      // is infinite, so give it a normal minimum size here.
                      minimumSize: const Size(0, 56),
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                      textStyle: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  child: PartnerButton(
                    label: expired ? 'Request expired' : 'Accept job',
                    onPressed: expired ? null : () => _accept(job),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.secondary),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textPrimary))),
        ],
      ),
    );
  }
}

/// Grey-blue placeholder for a photo, labelled ("Entry", "Gate, before").
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFDCE7F7),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 2),
      ),
      child: Text(label, style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textSecondary)),
    );
  }
}

