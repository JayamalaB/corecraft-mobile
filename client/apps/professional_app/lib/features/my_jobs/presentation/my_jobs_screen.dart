import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../../shared/widgets/saved_data_banner.dart';
import '../../enquiries/enquiries_tab.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_format.dart';

/// True when [job] matches the search text: service, customer, booking code, area or
/// address (TL team's UI/UX guide: "Search and filters: find anything").
bool jobMatches(Job job, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [job.title, job.customerName, job.id, job.area, job.address].any((text) => text.toLowerCase().contains(q));
}

/// Jobs tab (mock page 9): Upcoming, Ongoing and Completed jobs, and customer Enquiries.
/// `/my-jobs?tab=enquiries` opens straight on Enquiries (Home's quick action).
class MyJobsScreen extends StatefulWidget {
  const MyJobsScreen({super.key});

  @override
  State<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends State<MyJobsScreen> {
  final JobsStore _store = getIt<JobsStore>();
  final TextEditingController _search = TextEditingController();
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    // Load once, after this frame (never notify listeners in the middle of a build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_store.state == JobsLoadState.idle) _store.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
        _searchOpen = !_searchOpen;
        if (!_searchOpen) _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    final openTab = GoRouterState.of(context).uri.queryParameters['tab'];
    return ListenableBuilder(
      listenable: Listenable.merge([_store, _search]),
      builder: (context, _) {
        List<Job> filter(List<Job> jobs) => jobs.where((j) => jobMatches(j, _search.text)).toList();
        final upcoming = filter(_store.upcoming);
        final ongoing = filter(_store.ongoing);
        final completed = filter(_store.completed);
        final error = _store.state == JobsLoadState.error ? _store.errorMessage : null;
        final searching = _search.text.trim().isNotEmpty;
        final savedAt = _store.savedAt;
        return DefaultTabController(
          // A new key when Home asks for a tab, so the tabs open there.
          key: ValueKey(openTab),
          // Enquiries when asked; else Ongoing when a job is running, so it is one tap away.
          initialIndex: openTab == 'enquiries' ? 3 : (_store.ongoing.isNotEmpty && _store.upcoming.isEmpty ? 1 : 0),
          length: 4,
          child: Scaffold(
            body: Column(
              children: [
                Container(
                  color: AppColors.secondary,
                  padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 20, right: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: _searchOpen
                                  ? TextField(
                                      controller: _search,
                                      autofocus: true,
                                      style: GoogleFonts.inter(fontSize: 16, color: Colors.white),
                                      cursorColor: Colors.white,
                                      decoration: InputDecoration(
                                        hintText: 'Search customer, service or BK code',
                                        hintStyle: GoogleFonts.inter(fontSize: 15, color: Colors.white.withValues(alpha: 0.7)),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                      ),
                                    )
                                  : Text(
                                      'My jobs',
                                      style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
                                    ),
                            ),
                            IconButton(
                              tooltip: _searchOpen ? 'Close search' : 'Search jobs',
                              onPressed: _toggleSearch,
                              icon: Icon(_searchOpen ? Icons.close : Icons.search, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 12),
                        dividerColor: Colors.transparent,
                        indicatorColor: AppColors.accent,
                        indicatorWeight: 3,
                        indicatorSize: TabBarIndicatorSize.label,
                        labelColor: Colors.white,
                        unselectedLabelColor: Colors.white.withValues(alpha: 0.8),
                        labelStyle: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w700),
                        unselectedLabelStyle: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w400),
                        tabs: [
                          Tab(text: 'Upcoming (${upcoming.length})'),
                          Tab(text: 'Ongoing (${ongoing.length})'),
                          Tab(text: searching ? 'Completed (${completed.length})' : 'Completed'),
                          const Tab(text: 'Enquiries'),
                        ],
                      ),
                    ],
                  ),
                ),
                if (savedAt != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: SavedDataBanner(savedAt: savedAt, onRetry: () => _store.load(force: true)),
                  ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _JobList(
                        jobs: upcoming,
                        emptyTitle: 'No upcoming jobs',
                        emptyMessage: 'Jobs you accept will show up here.',
                        footer: const _StatusTip(),
                        error: error,
                        onRetry: () => _store.load(force: true),
                        searching: searching,
                      ),
                      _JobList(
                        jobs: ongoing,
                        emptyTitle: 'Nothing in progress',
                        emptyMessage: 'Start a trip from an upcoming job.',
                        error: error,
                        onRetry: () => _store.load(force: true),
                        searching: searching,
                      ),
                      _JobList(
                        jobs: completed,
                        emptyTitle: 'No completed jobs yet',
                        emptyMessage: 'Finished jobs and their payouts appear here.',
                        error: error,
                        onRetry: () => _store.load(force: true),
                        searching: searching,
                      ),
                      const EnquiriesTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _JobList extends StatelessWidget {
  const _JobList({
    required this.jobs,
    required this.emptyTitle,
    required this.emptyMessage,
    this.footer,
    this.error,
    this.onRetry,
    this.searching = false,
  });

  final List<Job> jobs;
  final String emptyTitle;
  final String emptyMessage;
  final Widget? footer;

  /// Set when the jobs could not be loaded (and nothing is saved on the phone).
  final String? error;
  final VoidCallback? onRetry;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty && error != null) {
      return EmptyView(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your jobs",
        message: error,
        actionLabel: 'Try again',
        action: onRetry,
      );
    }
    if (jobs.isEmpty && searching) {
      return const EmptyView(title: 'No matching jobs', message: 'Try a customer name, service or booking code.', icon: Icons.search_off);
    }
    if (jobs.isEmpty) {
      return EmptyView(title: emptyTitle, message: emptyMessage, icon: Icons.work_outline);
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      children: [
        for (final job in jobs) ...[
          _JobCard(job: job, onTap: () => context.push('/job-execution/${job.id}')),
          const SizedBox(height: AppSpacing.md),
        ],
        if (footer != null) footer!,
      ],
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.onTap});

  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = job.completedAt ?? job.start;
    final isCompleted = job.status == JobStatus.completed;
    final secondLine = switch (job.status) {
      JobStatus.onTheWay => 'On the way · ${job.area}',
      JobStatus.inProgress => 'In progress · ${job.area}',
      _ when isCompleted => 'Completed · ${job.area}',
      _ => '${JobFormat.time(job.start)} · ${job.area}',
    };
    final paymentText = isCompleted
        ? (job.payoutStatus == PayoutStatus.paid ? 'Received' : 'Payout pending')
        : job.paymentMode.label;

    return PartnerCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Row(
        children: [
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: isCompleted ? AppColors.background : AppColors.primaryTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 2),
            ),
            child: Column(
              children: [
                Text(
                  JobFormat.weekdays[date.weekday - 1].toUpperCase(),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.secondary),
                ),
                Text(
                  '${date.day}',
                  style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  secondLine,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: job.status.isOngoing ? const Color(0xFF8A4B00) : AppColors.textSecondary,
                    fontWeight: job.status.isOngoing ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatRupees(job.amount)} · $paymentText',
                  style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

class _StatusTip extends StatelessWidget {
  const _StatusTip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: AppColors.warningTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule, color: Color(0xFFB45309)),
          const SizedBox(width: AppSpacing.md - 4),
          Expanded(
            child: Text(
              'Update your status at each step so customers can follow the job.',
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF8A4B00)),
            ),
          ),
        ],
      ),
    );
  }
}
