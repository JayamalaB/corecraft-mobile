import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/contact_links.dart';
import '../../../shared/refresh.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_format.dart';

const _stepLabels = ['Accepted', 'On the way', 'In progress', 'Completed'];

/// Real bookings have 3 steps (admin team's flow: assigned → in_progress → completed).
const _liveStepLabels = ['Assigned', 'In progress', 'Completed'];

/// One accepted job (mock page 8): status steps, customer, work checklist, photos,
/// and the button that moves the job to its next status.
class JobExecutionScreen extends StatelessWidget {
  const JobExecutionScreen({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context) {
    final store = getIt<JobsStore>();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final job = store.byId(jobId);
        void close() => context.canPop() ? context.pop() : context.go('/my-jobs');

        if (job == null || job.status == JobStatus.requested || job.status == JobStatus.rejected) {
          return Scaffold(
            body: Column(
              children: [
                StepHeader(title: 'Job', onBack: close),
                const Expanded(
                  child: EmptyView(title: 'Job not found', message: 'It may have been cancelled.'),
                ),
              ],
            ),
          );
        }

        final canWork = job.status == JobStatus.inProgress;
        return Scaffold(
          body: Column(
            children: [
              StepHeader(
                title: job.title,
                subtitle: JobFormat.caseLine(job),
                onBack: close,
                totalSteps: store.isLive ? 3 : 4,
                currentStep: store.isLive ? _liveStepFor(job.status) : _stepFor(job.status),
                stepLabels: store.isLive ? _liveStepLabels : _stepLabels,
              ),
              Expanded(
                // Pull down to see the CoreCraft team's latest change (time, cancel).
                child: RefreshIndicator(
                  onRefresh: () => refreshOrTell(context, () => store.load(force: true), gotFresh: () => store.isFresh),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.md + 4),
                    children: [
                      _CustomerCard(job: job),
                      const SizedBox(height: AppSpacing.md),
                      _JobInfoCard(job: job),
                      const SizedBox(height: AppSpacing.md),
                      if (job.status == JobStatus.completed) ...[
                        _CompletedBanner(job: job),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (job.checklist.isNotEmpty) ...[
                        PartnerCard(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _CardTitle('Work checklist'),
                              if (job.status == JobStatus.accepted || job.status == JobStatus.onTheWay)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'You can tick items once you start the work.',
                                    style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                                  ),
                                ),
                              const SizedBox(height: 6),
                              for (var i = 0; i < job.checklist.length; i++)
                                _ChecklistRow(
                                  item: job.checklist[i],
                                  onTap: canWork ? () => store.toggleChecklistItem(job.id, i) : null,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      // TODO(uploads): real photos via the admin API (POST /api/files); hidden for real jobs.
                      if (!store.isLive)
                        PartnerCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _CardTitle('Work photos'),
                            const SizedBox(height: AppSpacing.sm + 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _PhotoColumn(
                                    label: 'Before',
                                    photos: job.beforePhotos,
                                    onAdd: job.status == JobStatus.onTheWay || canWork
                                        ? () => store.addPhoto(job.id, after: false)
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: _PhotoColumn(
                                    label: 'After',
                                    photos: job.afterPhotos,
                                    onAdd: canWork ? () => store.addPhoto(job.id, after: true) : null,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (job.status != JobStatus.completed) _ActionBar(job: job, store: store),
            ],
          ),
        );
      },
    );
  }

  /// How many of the 3 step bars are filled (real bookings).
  static int _liveStepFor(JobStatus status) => switch (status) {
        JobStatus.completed => 3,
        JobStatus.inProgress || JobStatus.onTheWay => 2,
        _ => 1,
      };

  /// How many of the 4 step bars are filled.
  static int _stepFor(JobStatus status) => switch (status) {
        JobStatus.accepted => 1,
        JobStatus.onTheWay => 2,
        JobStatus.inProgress => 3,
        JobStatus.completed => 4,
        JobStatus.requested || JobStatus.rejected => 0,
      };
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.job, required this.store});

  final Job job;
  final JobsStore store;

  Future<void> _complete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark job completed?'),
        content: Text(
          job.paymentMode == PaymentMode.payAfterJob
              ? 'Collect ${formatRupees(job.amount)} from the customer before you leave.'
              : 'The customer will be asked to confirm and rate your work.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Yes, completed')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    store.advance(job.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Great work! ${formatRupees(job.amount)} added to your earnings.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (store.isLive) return _liveActions(context);
    final (label, orange, hint) = switch (job.status) {
      JobStatus.accepted => ('Start trip', false, null),
      JobStatus.onTheWay => ("I've arrived · Start work", false, null),
      _ => (
          'Mark job completed',
          true,
          !job.isChecklistDone
              ? 'Tick every checklist item to complete the job.'
              : job.afterPhotos.isEmpty
                  ? 'Add at least one "After" photo to complete the job.'
                  : null,
        ),
    };
    final isFinalStep = job.status == JobStatus.inProgress;
    return BottomActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hint != null) ...[
            Text(hint, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpacing.sm),
          ],
          PartnerButton(
            label: label,
            orange: orange,
            onPressed: hint != null
                ? null
                : isFinalStep
                    ? () => _complete(context)
                    : () => store.advance(job.id),
          ),
        ],
      ),
    );
  }
}

extension on _ActionBar {
  /// Real bookings (admin team's flow): assigned → Start job → in progress → Mark job
  /// completed → completed. Each step is saved on the server and appears in the admin panel.
  Widget _liveActions(BuildContext context) {
    final busy = store.busyJobId == job.id;
    final isStart = job.status == JobStatus.accepted;
    return BottomActionBar(
      child: PartnerButton(
        label: busy ? 'Saving…' : (isStart ? 'Start job' : 'Mark job completed'),
        orange: !isStart,
        onPressed: store.busyJobId != null ? null : () => _confirmAndSend(context, isStart),
      ),
    );
  }

  Future<void> _confirmAndSend(BuildContext context, bool isStart) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isStart ? 'Start this job?' : 'Mark job completed?'),
        content: Text(
          isStart
              ? 'Do this when you reach the customer and begin the work. The CoreCraft team will see it as "In progress".'
              : 'Only when the work is finished. The CoreCraft team will see it as "Completed".',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Not yet')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isStart ? 'Yes, start' : 'Yes, completed'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = isStart ? await store.startJob(job.id) : await store.completeJob(job.id);
    messenger.showSnackBar(
      SnackBar(content: Text(error ?? (isStart ? 'Job started. All the best!' : 'Great work! Job marked completed.'))),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.primary),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.job});

  final Job job;

  /// Shows the number or address with a button that opens the dialer / maps, and Copy.
  void _showContact(BuildContext context, {required bool phone}) {
    final value = phone ? job.customerPhone : job.address;
    // Add the city when the address doesn't name it, so maps finds the right town.
    final place = job.city.isEmpty || value.toLowerCase().contains(job.city.toLowerCase()) ? value : '$value, ${job.city}';
    final link = phone ? ContactLinks.call(value) : ContactLinks.directions(place);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                phone ? 'Call ${job.customerName}' : 'Directions',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                value.isEmpty ? (phone ? 'No phone number on this booking' : 'No address on this booking') : value,
                style: GoogleFonts.inter(fontSize: 17, color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.md),
              if (link != null) ...[
                PartnerButton(
                  label: phone ? 'Call now' : 'Open in Maps',
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final opened = await ContactLinks.open(link);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (!opened) {
                      messenger.showSnackBar(
                        SnackBar(content: Text(phone ? 'Could not open the dialer' : 'Could not open maps')),
                      );
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (value.isNotEmpty)
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: value));
                    if (!sheetContext.mounted) return;
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
                  },
                  child: Text(phone ? 'Copy number' : 'Copy address'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PartnerCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.customerName,
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(job.address, style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(
                  '${JobFormat.relativeDay(job.start)} · ${JobFormat.timeRange(job.start, job.end)}',
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          _SquareIconButton(
            icon: Icons.navigation_outlined,
            tooltip: 'Directions',
            onTap: () => _showContact(context, phone: false),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          _SquareIconButton(
            icon: Icons.call_outlined,
            tooltip: 'Call customer',
            onTap: () => _showContact(context, phone: true),
          ),
        ],
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: AppColors.border)),
            child: Icon(icon, size: 22, color: AppColors.secondary),
          ),
        ),
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({required this.item, required this.onTap});

  final ChecklistItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: item.done ? AppColors.success : AppColors.surface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: item.done ? AppColors.success : AppColors.textSecondary.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
              child: item.done ? const Icon(Icons.check, size: 17, color: Colors.white) : null,
            ),
            const SizedBox(width: AppSpacing.md - 2),
            Expanded(
              child: Text(item.label, style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoColumn extends StatelessWidget {
  const _PhotoColumn({required this.label, required this.photos, required this.onAdd});

  final String label;
  final List<String> photos;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        for (final photo in photos) ...[
          Container(
            height: 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFDCE7F7),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 2),
            ),
            child: Text(photo, style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (onAdd != null)
          InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 2),
            child: CustomPaint(
              painter: _DashedBorderPainter(),
              child: SizedBox(
                height: 68,
                child: Center(
                  child: Text(
                    '+ Add photo',
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.secondary),
                  ),
                ),
              ),
            ),
          )
        else if (photos.isEmpty)
          Container(
            height: 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 2),
            ),
            child: Text('No photo', style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textHint)),
          ),
      ],
    );
  }
}

/// Dashed rounded outline for the "+ Add photo" box.
class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppSpacing.radiusMd - 2)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Money and the customer's note: so the partner knows whether to collect cash.
class _JobInfoCard extends StatelessWidget {
  const _JobInfoCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final note = job.requirements['Customer note'];
    final paid = job.paymentMode == PaymentMode.paidOnline;
    Widget row(IconData icon, String label, String value, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: color ?? AppColors.secondary),
              const SizedBox(width: AppSpacing.sm + 4),
              SizedBox(
                width: 96,
                child: Text(label, style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
              ),
              Expanded(
                child: Text(
                  value,
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w600, color: color ?? AppColors.textPrimary),
                ),
              ),
            ],
          ),
        );
    return PartnerCard(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        children: [
          row(Icons.receipt_long_outlined, 'Job value', formatRupees(job.amount)),
          row(
            paid ? Icons.check_circle_outline : Icons.payments_outlined,
            'Payment',
            paid ? 'Customer paid online' : 'Not paid yet: collect ${formatRupees(job.amount)} after the job',
            color: paid ? const Color(0xFF15803D) : const Color(0xFF8A4B00),
          ),
          if (note != null && note.trim().isNotEmpty) row(Icons.sticky_note_2_outlined, 'Customer note', note),
        ],
      ),
    );
  }
}

class _CompletedBanner extends StatelessWidget {
  const _CompletedBanner({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final paid = job.payoutStatus == PayoutStatus.paid;
    final day = JobFormat.relativeDay(job.completedAt!);
    final when = day == 'Today' ? 'today' : 'on ${JobFormat.day(job.completedAt!)}';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.successTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_outlined, color: Color(0xFF15803D)),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(
            child: Text(
              'Completed $when · ${formatRupees(job.amount)} ${paid ? 'received' : 'payout pending'}',
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF15803D), fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
