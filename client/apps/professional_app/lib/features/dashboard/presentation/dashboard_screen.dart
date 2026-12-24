import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../../shared/widgets/saved_data_banner.dart';
import '../../enquiries/enquiries_store.dart';
import '../../help/help_sheet.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_format.dart';
import '../../jobs/presentation/reject_reason_sheet.dart';
import '../../my_profile/my_profile_store.dart';

/// Home tab (mock page 6): greeting, online switch, stats, new job request, today's schedule.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Name and rating come from the real database (GET /professional/me).
  final JobsStore _store = getIt<JobsStore>();
  final MyProfileStore _profileStore = getIt<MyProfileStore>();
  final EnquiriesStore _enquiries = getIt<EnquiriesStore>();

  @override
  void initState() {
    super.initState();
    // After the first frame, so listeners are never notified in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _profileStore.load();
      _store.load();
      _enquiries.load(); // for the count on the Enquiries shortcut
    });
  }

  /// Online/Offline is saved on the partner's record (isAvailable). Only partners who are
  /// online get new jobs from the CoreCraft team.
  Future<void> _setOnline(bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _profileStore.setAvailable(value);
    // Online partners see new enquiries; offline ones only their own quotes.
    if (error == null) unawaited(getIt<EnquiriesStore>().load(force: true));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ?? (value ? 'You are online. New jobs can be assigned to you.' : 'You are offline. No new jobs will be assigned.'),
        ),
      ),
    );
  }

  Future<void> _decline(Job request) async {
    final reason = await showRejectReasonSheet(context);
    if (reason == null) return;
    _store.reject(request.id, reason);
  }

  /// Jobs still to do today (upcoming or running), earliest first.
  List<Job> get _todaysJobs {
    final today = DateUtils.dateOnly(DateTime.now());
    return [..._store.ongoing, ..._store.upcoming]
        .where((job) => DateUtils.isSameDay(job.start, today))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  int get _earningsThisWeek {
    final today = DateUtils.dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return _store.completed
        .where((job) => !job.completedAt!.isBefore(monday))
        .fold(0, (sum, job) => sum + job.earning);
  }

  /// When the phone is offline and Home shows saved data: the oldest saved time.
  DateTime? get _savedAt {
    final times = [_store.savedAt, _profileStore.savedAt].whereType<DateTime>().toList()..sort();
    return times.isEmpty ? null : times.first;
  }

  void _reloadAll() {
    _profileStore.load(force: true);
    _store.load(force: true);
    _enquiries.load(force: true);
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_store, _profileStore, _enquiries]),
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final request = _store.pendingRequest;
    final todaysJobs = _todaysJobs;
    final me = _profileStore.profile;
    final name = me?.name ?? (_profileStore.state == MyProfileState.loading ? '…' : 'Partner');
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Blue header with the stats card overlapping its bottom edge.
          Stack(
            children: [
              Container(height: 150 + MediaQuery.paddingOf(context).top, color: AppColors.secondary),
              Padding(
                padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _greeting,
                                style: GoogleFonts.inter(fontSize: 14, color: Colors.white.withValues(alpha: 0.85)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                name,
                                style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        _OnlineSwitch(
                          isOnline: me?.isAvailable ?? false,
                          // Disabled until the real profile is loaded, while saving, and for
                          // partners who can't work (e.g. suspended).
                          onChanged: me == null || !me.canWork || _profileStore.savingAvailability ? null : _setOnline,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _StatsCard(
                      jobsToday: todaysJobs.length,
                      earningsThisWeek: _earningsThisWeek,
                      rating: me?.rating ?? 0,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // (Partners with no record, under review or rejected never get here: AccountGate.)
                if (_savedAt != null) ...[
                  SavedDataBanner(savedAt: _savedAt!, onRetry: _reloadAll),
                  const SizedBox(height: AppSpacing.md),
                ] else if (_profileStore.state == MyProfileState.error || _store.state == JobsLoadState.error) ...[
                  _ProfileNotice(
                    icon: Icons.cloud_off_outlined,
                    message: _profileStore.errorMessage ?? _store.errorMessage ?? "Couldn't load your data.",
                    onRetry: _reloadAll,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_profileStore.access == AccountAccess.suspended) ...[
                  const _ProfileNotice(
                    icon: Icons.block,
                    message: 'Your account is suspended, so no new jobs will be assigned. '
                        'Please contact the CoreCraft team.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                _QuickActions(
                  newEnquiries: _enquiries.canQuote ? _enquiries.newEnquiries.length : 0,
                  onEnquiries: () => context.go('/my-jobs?tab=enquiries'),
                  onDocuments: () => context.push('/kyc?from=profile'),
                  onAvailability: () => context.push('/availability?from=profile'),
                  onHelp: () => showHelpSheet(context),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (request != null) ...[
                  _JobRequestCard(
                    // Keyed by id so a new offer gets a fresh countdown.
                    key: ValueKey(request.id),
                    request: request,
                    onAccept: () => context.push('/job-request/${request.id}'),
                    onDecline: () => _decline(request),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                SectionTitle(
                  "Today's schedule",
                  actionLabel: 'All jobs',
                  onAction: () => context.go('/my-jobs'),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (todaysJobs.isEmpty)
                  const EmptyView(title: 'No jobs today', message: 'New jobs will show up here.')
                else
                  for (var i = 0; i < todaysJobs.length; i++) ...[
                    _ScheduleTile(
                      job: todaysJobs[i],
                      // The first job not yet started is "Next"; later ones are "Scheduled".
                      isNext: todaysJobs[i].status == JobStatus.accepted &&
                          !todaysJobs.take(i).any((j) => j.status == JobStatus.accepted),
                      onTap: () => context.push('/job-execution/${todaysJobs[i].id}'),
                    ),
                    const SizedBox(height: AppSpacing.sm + 4),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnlineSwitch extends StatelessWidget {
  const _OnlineSwitch({required this.isOnline, required this.onChanged});

  final bool isOnline;

  /// Null = disabled.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final color = isOnline ? AppColors.success : AppColors.textSecondary;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppSpacing.radiusCircle),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCircle),
        onTap: onChanged == null ? null : () => onChanged!(!isOnline),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Text(
                isOnline ? 'Online' : 'Offline',
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.jobsToday, required this.earningsThisWeek, required this.rating});

  final int jobsToday;
  final int earningsThisWeek;
  final double rating;

  @override
  Widget build(BuildContext context) {
    Widget stat(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                value,
                style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.primary),
              ),
              const SizedBox(height: 4),
              Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
            ],
          ),
        );
    const divider = SizedBox(height: 44, child: VerticalDivider(color: AppColors.border, width: 1));

    return PartnerCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md + 4),
      child: Row(
        children: [
          stat('$jobsToday', 'Jobs today'),
          divider,
          stat(formatRupees(earningsThisWeek), 'This week'),
          divider,
          stat(rating.toStringAsFixed(1), 'Rating'),
        ],
      ),
    );
  }
}

/// Navy card with a live countdown to the response deadline.
class _JobRequestCard extends StatefulWidget {
  const _JobRequestCard({super.key, required this.request, required this.onAccept, required this.onDecline});

  final Job request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  State<_JobRequestCard> createState() => _JobRequestCardState();
}

class _JobRequestCardState extends State<_JobRequestCard> {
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

  String get _timeLeft {
    final left = widget.request.respondBy!.difference(DateTime.now());
    if (left.isNegative) return 'Expired';
    return 'Respond in ${JobFormat.countdown(left)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PillTag(label: 'New job request'),
              const Spacer(),
              Text(
                _timeLeft,
                style: GoogleFonts.inter(fontSize: 14, color: Colors.white.withValues(alpha: 0.85)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            widget.request.title,
            style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            '${JobFormat.day(widget.request.start)} · ${JobFormat.partOfDay(widget.request.start)} · '
            '${widget.request.city} · ${widget.request.distanceKm} km',
            style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: widget.onAccept,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                      textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('View and accept'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: widget.onDecline,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                      textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Decline'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({required this.job, required this.isNext, required this.onTap});

  final Job job;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, background, foreground) = switch (job.status) {
      JobStatus.onTheWay => ('On the way', AppColors.warningTint, const Color(0xFF8A4B00)),
      JobStatus.inProgress => ('In progress', AppColors.successTint, const Color(0xFF15803D)),
      _ when isNext => ('Next', AppColors.warningTint, const Color(0xFF8A4B00)),
      _ => ('Scheduled', AppColors.primaryTint, AppColors.secondary),
    };
    return PartnerCard(
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Column(
              children: [
                Text(
                  JobFormat.clock(job.start),
                  style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.secondary),
                ),
                Text(JobFormat.period(job.start), style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 40, child: VerticalDivider(color: AppColors.border, width: 20)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.detail == null ? job.title : '${job.title} · ${job.detail}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${job.customerName} · ${job.area}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          PillTag(label: label, background: background, foreground: foreground),
        ],
      ),
    );
  }
}

/// Shown when GET /professional/me finds no record for this number, or fails.
class _ProfileNotice extends StatelessWidget {
  const _ProfileNotice({required this.icon, required this.message, this.onRetry});

  final IconData icon;
  final String message;

  /// Shows a Retry button when given.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.warningTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFB45309)),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF8A4B00)),
            ),
          ),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Shortcuts for the most-used tasks (TL team's UI/UX guide: "Quick actions on home").
/// Only things the bottom bar doesn't already open in one tap (so no Earnings here).
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.newEnquiries,
    required this.onEnquiries,
    required this.onDocuments,
    required this.onAvailability,
    required this.onHelp,
  });

  final int newEnquiries;
  final VoidCallback onEnquiries;
  final VoidCallback onDocuments;
  final VoidCallback onAvailability;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    Widget action(IconData icon, String label, VoidCallback onTap, {int badge = 0}) => Expanded(
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Column(
                  children: [
                    Badge(
                      isLabelVisible: badge > 0,
                      label: Text('$badge'),
                      backgroundColor: AppColors.accent,
                      child: Icon(icon, color: AppColors.secondary, size: 26),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        action(Icons.request_quote_outlined, 'Enquiries', onEnquiries, badge: newEnquiries),
        const SizedBox(width: AppSpacing.sm),
        action(Icons.schedule, 'Work hours', onAvailability),
        const SizedBox(width: AppSpacing.sm),
        action(Icons.description_outlined, 'Documents', onDocuments),
        const SizedBox(width: AppSpacing.sm),
        action(Icons.support_agent, 'Help', onHelp),
      ],
    );
  }
}
