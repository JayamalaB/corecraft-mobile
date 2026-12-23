import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_format.dart';

/// Jobs tab (mock page 9): Upcoming, Ongoing and Completed jobs.
class MyJobsScreen extends StatelessWidget {
  const MyJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = getIt<JobsStore>();
    // Load once, after this frame (never notify listeners in the middle of a build).
    if (store.state == JobsLoadState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.load());
    }
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final upcoming = store.upcoming;
        final ongoing = store.ongoing;
        final completed = store.completed;
        return DefaultTabController(
          // Open on Ongoing when a job is running, so it is one tap away.
          initialIndex: ongoing.isNotEmpty && upcoming.isEmpty ? 1 : 0,
          length: 3,
          child: Scaffold(
            body: Column(
              children: [
                Container(
                  color: AppColors.secondary,
                  padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          'My jobs',
                          style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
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
                          const Tab(text: 'Completed'),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _JobList(
                        jobs: upcoming,
                        emptyTitle: 'No upcoming jobs',
                        emptyMessage: 'Jobs you accept will show up here.',
                        footer: const _StatusTip(),
                      ),
                      _JobList(
                        jobs: ongoing,
                        emptyTitle: 'Nothing in progress',
                        emptyMessage: 'Start a trip from an upcoming job.',
                      ),
                      _JobList(
                        jobs: completed,
                        emptyTitle: 'No completed jobs yet',
                        emptyMessage: 'Finished jobs and their payouts appear here.',
                      ),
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
  const _JobList({required this.jobs, required this.emptyTitle, required this.emptyMessage, this.footer});

  final List<Job> jobs;
  final String emptyTitle;
  final String emptyMessage;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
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
