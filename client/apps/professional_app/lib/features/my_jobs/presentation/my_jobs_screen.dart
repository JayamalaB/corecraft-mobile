import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/refresh.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../../shared/widgets/saved_data_banner.dart';
import '../../enquiries/enquiries_tab.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/jobs_store.dart';
import '../../jobs/presentation/job_cards.dart';
import '../../jobs/presentation/job_format.dart';

/// True when [job] matches the search text: service, customer, booking code, area or
/// address (TL team's UI/UX guide: "Search and filters: find anything").
bool jobMatches(Job job, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [job.title, job.customerName, job.id, job.area, job.address].any((text) => text.toLowerCase().contains(q));
}

/// True when the customer has paid for the booking.
bool jobIsPaid(Job job) => job.paymentMode == PaymentMode.paidOnline;

/// What the partner earns on a finished job, as shown on the Done tab: 0 until the
/// customer pays, never below 0.
int shownEarning(Job job) => jobIsPaid(job) ? math.max(0, job.earning) : 0;

/// One heading on the Jobs tab with its jobs ("TODAY · 2 jobs", "DECEMBER 2026 · 3 jobs").
class JobGroup {
  JobGroup(this.title, this.jobs);

  final String title;
  final List<Job> jobs;

  int get earned => jobs.fold(0, (sum, job) => sum + shownEarning(job));
}

String _jobCount(int n) => n == 1 ? '1 job' : '$n jobs';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Upcoming jobs by day, in the order given: "Today", "Tomorrow", "Sat, 27 Dec".
List<JobGroup> groupJobsByDay(List<Job> jobs) {
  final groups = <String, List<Job>>{};
  for (final job in jobs) {
    groups.putIfAbsent(JobFormat.relativeDay(job.start), () => []).add(job);
  }
  return [for (final e in groups.entries) JobGroup(e.key, e.value)];
}

/// Finished jobs by month, in the order given: "December 2026".
List<JobGroup> groupJobsByMonth(List<Job> jobs) {
  final groups = <String, List<Job>>{};
  for (final job in jobs) {
    final d = job.completedAt ?? job.start;
    groups.putIfAbsent('${_monthNames[d.month - 1]} ${d.year}', () => []).add(job);
  }
  return [for (final e in groups.entries) JobGroup(e.key, e.value)];
}

/// Jobs tab: Upcoming (by day), In progress, Done (by month) and customer Enquiries.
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

  Future<void> _refresh() => refreshOrTell(context, () => _store.load(force: true), gotFresh: () => _store.isFresh);

  void _open(Job job) => context.push('/job-execution/${job.id}');

  @override
  Widget build(BuildContext context) {
    final openTab = GoRouterState.of(context).uri.queryParameters['tab'];
    return ListenableBuilder(
      listenable: Listenable.merge([_store, _search]),
      builder: (context, _) {
        List<Job> filter(List<Job> jobs) => jobs.where((j) => jobMatches(j, _search.text)).toList();
        final upcoming = filter(_store.upcoming);
        final ongoing = filter(_store.ongoing);
        final done = filter(_store.completed);
        final error = _store.state == JobsLoadState.error ? _store.errorMessage : null;
        final searching = _search.text.trim().isNotEmpty;
        final savedAt = _store.savedAt;
        // The first upcoming job of all (not of the search) is the "Next" one.
        final nextId = _store.upcoming.isEmpty ? null : _store.upcoming.first.id;

        Widget list({required bool isEmpty, required String emptyTitle, required String emptyMessage, required List<Widget> children}) =>
            _JobList(
              isEmpty: isEmpty,
              emptyTitle: emptyTitle,
              emptyMessage: emptyMessage,
              error: error,
              searching: searching,
              onRefresh: _refresh,
              children: children,
            );

        return DefaultTabController(
          // A new key when Home asks for a tab, so the tabs open there.
          key: ValueKey(openTab),
          // Enquiries when asked; else In progress when a job is running, so it is one tap away.
          initialIndex: openTab == 'enquiries' ? 3 : (_store.ongoing.isNotEmpty && _store.upcoming.isEmpty ? 1 : 0),
          length: 4,
          child: Scaffold(
            body: Column(
              children: [
                _Header(
                  searchOpen: _searchOpen,
                  search: _search,
                  onToggleSearch: _toggleSearch,
                  tabs: [
                    _TabLabel('Upcoming', upcoming.length),
                    _TabLabel('In progress', ongoing.length),
                    _TabLabel('Done', done.length),
                    const Tab(text: 'Enquiries'),
                  ],
                ),
                if (savedAt != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: SavedDataBanner(savedAt: savedAt, onRetry: _refresh),
                  ),
                Expanded(
                  child: TabBarView(
                    children: [
                      list(
                        isEmpty: upcoming.isEmpty,
                        emptyTitle: 'No upcoming jobs',
                        emptyMessage: 'The CoreCraft team will assign jobs to you here.',
                        children: [
                          for (final group in groupJobsByDay(upcoming)) ...[
                            _GroupHeading('${group.title.toUpperCase()} · ${_jobCount(group.jobs.length)}'),
                            for (final job in group.jobs) ...[
                              _UpcomingCard(job: job, isNext: job.id == nextId, onTap: () => _open(job)),
                              const SizedBox(height: AppSpacing.md),
                            ],
                          ],
                        ],
                      ),
                      list(
                        isEmpty: ongoing.isEmpty,
                        emptyTitle: 'Nothing in progress',
                        emptyMessage: 'Start a job from Upcoming.',
                        children: [
                          for (final job in ongoing) ...[
                            NextJobCard(job: job, onOpen: () => _open(job)),
                            const SizedBox(height: AppSpacing.md),
                          ],
                        ],
                      ),
                      list(
                        isEmpty: done.isEmpty,
                        emptyTitle: 'No finished jobs yet',
                        emptyMessage: 'Jobs you complete and what you earn show up here.',
                        children: [
                          for (final group in groupJobsByMonth(done)) ...[
                            _GroupHeading(
                              '${group.title.toUpperCase()} · ${_jobCount(group.jobs.length)} · '
                              '${formatRupees(group.earned)} earned',
                            ),
                            for (final job in group.jobs) ...[
                              _DoneCard(job: job, onTap: () => _open(job)),
                              const SizedBox(height: AppSpacing.md),
                            ],
                          ],
                        ],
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

/// "Upcoming 3": the count in a soft badge.
class _TabLabel extends StatelessWidget {
  const _TabLabel(this.label, this.count);

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('$count', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.searchOpen, required this.search, required this.onToggleSearch, required this.tabs});

  final bool searchOpen;
  final TextEditingController search;
  final VoidCallback onToggleSearch;
  final List<Widget> tabs;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                  child: searchOpen
                      ? TextField(
                          controller: search,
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
                  tooltip: searchOpen ? 'Close search' : 'Search jobs',
                  onPressed: onToggleSearch,
                  icon: Icon(searchOpen ? Icons.close : Icons.search, color: Colors.white),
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
            tabs: tabs,
          ),
        ],
      ),
    );
  }
}

/// One tab's list with pull-to-refresh, or its empty / error message (also pullable).
class _JobList extends StatelessWidget {
  const _JobList({
    required this.isEmpty,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.children,
    required this.onRefresh,
    this.error,
    this.searching = false,
  });

  final bool isEmpty;
  final String emptyTitle;
  final String emptyMessage;
  final List<Widget> children;
  final Future<void> Function() onRefresh;

  /// Set when the jobs could not be loaded (and nothing is saved on the phone).
  final String? error;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    Widget? empty;
    if (isEmpty && error != null) {
      empty = EmptyView(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your jobs",
        message: error,
        actionLabel: 'Try again',
        action: onRefresh,
      );
    } else if (isEmpty && searching) {
      empty = const EmptyView(title: 'No matching jobs', message: 'Try a customer name, service or booking code.', icon: Icons.search_off);
    } else if (isEmpty) {
      empty = EmptyView(title: emptyTitle, message: emptyMessage, icon: Icons.work_outline);
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: empty != null
          ? LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(height: box.maxHeight, child: empty),
              ),
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(AppSpacing.md + 4, AppSpacing.sm, AppSpacing.md + 4, AppSpacing.lg),
              children: children,
            ),
    );
  }
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, AppSpacing.md, 4, AppSpacing.sm),
      child: Text(
        text,
        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.textSecondary),
      ),
    );
  }
}

/// Upcoming job: time, service, booking code, customer, address, then price and Call / Map.
class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.job, required this.isNext, required this.onTap});

  final Job job;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paid = jobIsPaid(job);
    return PartnerCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 56, child: VerticalDivider(color: AppColors.border, width: 20)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.detail == null ? job.title : '${job.title} · ${job.detail}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '#${job.id} · ${job.customerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    Text(
                      jobPlace(job),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: isNext
                    ? const PillTag(label: 'Next', background: AppColors.warningTint, foreground: Color(0xFF8A4B00), fontSize: 12)
                    : const PillTag(label: 'Scheduled', background: AppColors.primaryTint, foreground: AppColors.secondary, fontSize: 12),
              ),
            ],
          ),
          const Divider(height: 18, color: AppColors.border),
          Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: formatRupees(job.amount),
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                      TextSpan(
                        text: paid ? ' · Paid online' : ' · Collect after job',
                        style: TextStyle(color: paid ? const Color(0xFF15803D) : const Color(0xFF8A4B00)),
                      ),
                    ],
                  ),
                  style: GoogleFonts.inter(fontSize: 13.5),
                ),
              ),
              IconButton(
                tooltip: 'Call customer',
                onPressed: () => callCustomer(context, job),
                icon: const Icon(Icons.call_outlined, color: AppColors.secondary),
              ),
              IconButton(
                tooltip: 'Open map',
                onPressed: () => openMap(context, job),
                icon: const Icon(Icons.navigation_outlined, color: AppColors.secondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Finished job: date, service, booking code, customer, what the partner earns.
class _DoneCard extends StatelessWidget {
  const _DoneCard({required this.job, required this.onTap});

  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = job.completedAt ?? job.start;
    final paid = jobIsPaid(job);
    return PartnerCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Column(
              children: [
                Text(
                  '${date.day}',
                  style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.secondary),
                ),
                Text(JobFormat.months[date.month - 1], style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 56, child: VerticalDivider(color: AppColors.border, width: 20)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '#${job.id} · ${job.customerName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        paid ? 'You earn ${formatRupees(shownEarning(job))}' : '${formatRupees(0)} so far',
                        style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ),
                    if (paid)
                      const PillTag(label: 'Paid ✓', background: AppColors.successTint, foreground: Color(0xFF15803D), fontSize: 12)
                    else
                      const PillTag(label: 'Not paid yet', background: AppColors.warningTint, foreground: Color(0xFF8A4B00), fontSize: 12),
                  ],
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
