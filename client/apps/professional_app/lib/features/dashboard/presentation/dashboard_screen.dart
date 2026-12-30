import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/refresh.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../../shared/widgets/saved_data_banner.dart';
import '../../enquiries/enquiries_store.dart';
import '../../help/help_sheet.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_cards.dart';
import '../../jobs/presentation/job_format.dart';
import '../../my_profile/my_profile_store.dart';

/// Home tab: greeting, online switch, money stats, the next job (Call / Map / Open), shortcuts
/// and the rest of today's jobs.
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
    // Going offline with jobs still to do: ask first (an accidental tap is easy).
    final jobsLeft = _store.ongoing.length + _store.upcoming.length;
    if (!value && jobsLeft > 0) {
      final goOffline = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Go offline?'),
          content: Text(
            'You still have ${jobsLeft == 1 ? '1 job' : '$jobsLeft jobs'} to do. '
            "${jobsLeft == 1 ? 'It stays' : 'They stay'} assigned to you. You just won't get new ones.",
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay online')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Go offline')),
          ],
        ),
      );
      if (goOffline != true || !mounted) return;
    }
    unawaited(HapticFeedback.selectionClick());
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

  /// Jobs still to do today (upcoming or running), earliest first.
  List<Job> get _todaysJobs {
    final today = DateUtils.dateOnly(DateTime.now());
    return [..._store.ongoing, ..._store.upcoming]
        .where((job) => DateUtils.isSameDay(job.start, today))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  /// The job to do now: the one in progress, else the earliest upcoming one (any day).
  Job? get _nextJob {
    final ongoing = _store.ongoing;
    if (ongoing.isNotEmpty) return ongoing.first;
    final upcoming = _store.upcoming;
    return upcoming.isEmpty ? null : upcoming.first;
  }

  int get _earningsToday {
    final today = DateUtils.dateOnly(DateTime.now());
    return _store.completed
        .where((job) => DateUtils.isSameDay(job.completedAt, today))
        .fold(0, (sum, job) => sum + job.earning);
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

  Future<void> _reloadAll() => Future.wait([
        _profileStore.load(force: true),
        _store.load(force: true),
        _enquiries.load(force: true),
      ]);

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
    final next = _nextJob;
    // Today's other jobs (the next job has its own card above).
    final todaysJobs = _todaysJobs.where((job) => job.id != next?.id).toList();
    final me = _profileStore.profile;
    final name = me?.name ?? (_profileStore.state == MyProfileState.loading ? '…' : 'Partner');
    final saving = _profileStore.savingAvailability;
    final status = switch (me) {
      null when _profileStore.state == MyProfileState.idle || _profileStore.state == MyProfileState.loading =>
        _Availability.loading,
      null => _Availability.unknown,
      final p when !p.canWork => _Availability.blocked,
      final p when p.isAvailable ?? false => _Availability.online,
      _ => _Availability.offline,
    };
    return Scaffold(
      body: Column(
        children: [
          // Fixed navy header: greeting, name and the online / offline card.
          Container(
            width: double.infinity,
            color: AppColors.secondary,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 16),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const SizedBox(height: AppSpacing.md),
                _AvailabilityCard(
                  status: status,
                  saving: saving,
                  onChanged: status == _Availability.online || status == _Availability.offline ? _setOnline : null,
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => refreshOrTell(
                context,
                _reloadAll,
                gotFresh: () => _profileStore.isFresh && _store.isFresh && _enquiries.isFresh,
              ),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                children: [
                  if (status == _Availability.offline && !saving) ...[
                    _OfflineBanner(onGoOnline: () => _setOnline(true)),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _StatsCard(
                    earningsToday: _earningsToday,
                    earningsThisWeek: _earningsThisWeek,
                    rating: me?.rating ?? 0,
                  ),
                  const SizedBox(height: AppSpacing.md),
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
                  if (next != null) ...[
                    NextJobCard(job: next, onOpen: () => context.push('/job-execution/${next.id}')),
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
                  SectionTitle(
                    next != null && DateUtils.isSameDay(next.start, DateTime.now()) ? 'Later today' : "Today's schedule",
                    actionLabel: 'All jobs',
                    onAction: () => context.go('/my-jobs'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (todaysJobs.isEmpty)
                    EmptyView(
                      title: next == null ? 'No jobs today' : 'Nothing else today',
                      message: next == null
                          ? 'Jobs the CoreCraft team gives you will show up here.'
                          : 'Your other jobs are in the Jobs tab.',
                    )
                  else
                    for (var i = 0; i < todaysJobs.length; i++) ...[
                      _ScheduleTile(
                        job: todaysJobs[i],
                        isNext: false, // the next job is the card above
                        onTap: () => context.push('/job-execution/${todaysJobs[i].id}'),
                      ),
                      const SizedBox(height: AppSpacing.sm + 4),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Availability { loading, unknown, online, offline, blocked }

/// White card in the Home header: online / offline with a real switch, a spinner while
/// saving, and a lock when the account can't take jobs (e.g. suspended).
class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({required this.status, required this.saving, required this.onChanged});

  final _Availability status;
  final bool saving;

  /// Null = can't be changed now.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final online = status == _Availability.online;
    // While saving, the profile already holds the new value.
    final (String title, String subtitle, Color dot) = switch (status) {
      _ when saving => (online ? 'Going online…' : 'Going offline…', 'Saving', AppColors.warning),
      _Availability.loading => ('Checking your status…', 'One moment', AppColors.border),
      _Availability.unknown => ("Couldn't load your status", 'Pull down to try again', AppColors.border),
      _Availability.blocked => ('Account suspended', 'Please contact the CoreCraft team', AppColors.error),
      _Availability.online => ("You're online", 'You can get new jobs', AppColors.success),
      _Availability.offline => ("You're offline", 'No new jobs will be assigned', AppColors.textSecondary),
    };
    final Widget trailing;
    if (saving || status == _Availability.loading) {
      trailing = const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
      );
    } else if (status == _Availability.blocked || status == _Availability.unknown) {
      trailing = Padding(
        padding: const EdgeInsets.all(12),
        child: Icon(status == _Availability.blocked ? Icons.lock_outline : Icons.cloud_off_outlined, color: AppColors.textSecondary),
      );
    } else {
      trailing = Switch(
        value: online,
        onChanged: onChanged,
        activeThumbColor: Colors.white,
        activeTrackColor: AppColors.success,
      );
    }
    final canTap = onChanged != null && !saving;
    return Semantics(
      toggled: online,
      label: title,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: canTap ? () => onChanged!(!online) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    boxShadow: [
                      if (online && !saving) BoxShadow(color: AppColors.success.withValues(alpha: 0.35), blurRadius: 0, spreadRadius: 4),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      Text(subtitle, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Orange reminder under the header while the partner is offline, with a one-tap fix.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.onGoOnline});

  final VoidCallback onGoOnline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.warningTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Color(0xFFB45309), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "You won't get new jobs while offline.",
              style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF8A4B00)),
            ),
          ),
          TextButton(
            onPressed: onGoOnline,
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF8A4B00)),
            child: Text('Go online', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.earningsToday, required this.earningsThisWeek, required this.rating});

  final int earningsToday;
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
          stat(formatRupees(earningsToday), 'Earned today'),
          divider,
          stat(formatRupees(earningsThisWeek), 'This week'),
          divider,
          stat(rating.toStringAsFixed(1), 'Rating'),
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
