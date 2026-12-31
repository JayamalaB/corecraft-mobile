import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/refresh.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../account/account_gate.dart';
import '../../help/help_sheet.dart';
import '../../my_profile/my_profile_store.dart';
import '../../profile_edit/edit_profile_screen.dart';
import '../../profile_edit/profile_request.dart';
import '../data/profile_demo_data.dart';

/// Profile tab (mock page 11): rating summary, recent reviews, settings links and log out.
class ProfileRatingsScreen extends StatelessWidget {
  const ProfileRatingsScreen({super.key});

  /// Name, verification and rating from the real database (GET /professional/me), and the
  /// star breakdown and reviews from GET /professional/profile/ratings (visible ones only).
  /// Until the real profile has loaded (or if it can't load) an empty placeholder is shown,
  /// never demo data.
  static PartnerProfile _merge(MyProfile? me, ProfileRatings? ratings) {
    if (me == null) {
      return const PartnerProfile(
        name: 'Partner',
        isVerified: false,
        rating: 0,
        reviewCount: 0,
        starCounts: [0, 0, 0, 0, 0],
        recentReviews: [],
        hasUnreadNotifications: false,
      );
    }
    return PartnerProfile(
      name: me.name,
      isVerified: me.status == 'active' || me.status == 'verified',
      // The admin panel's own rating is the official one; reviews give the breakdown.
      rating: me.rating ?? ratings?.average ?? 0,
      reviewCount: me.ratingCount ?? ratings?.count ?? 0,
      starCounts: ratings?.starCounts ?? const [0, 0, 0, 0, 0],
      recentReviews: ratings?.reviews ?? const [],
      hasUnreadNotifications: false,
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need an OTP to log in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    signOut(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = getIt<MyProfileStore>();
    // Load once, after this frame (never notify listeners in the middle of a build).
    if (store.state == MyProfileState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.load());
    }
    final requests = getIt<ProfileRequestStore>();
    if (requests.state == ProfileRequestState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => requests.load());
    }
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => _buildFor(context, _merge(store.profile, store.ratings), store.profile),
    );
  }

  Widget _buildFor(BuildContext context, PartnerProfile profile, MyProfile? me) {
    return Scaffold(
      body: Column(
        children: [
          // Fixed header: photo initials, name, verified badge.
          _ProfileHeader(profile: profile),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () {
                final store = getIt<MyProfileStore>();
                final requests = getIt<ProfileRequestStore>();
                // Both: an approved request shows up as new details on the profile.
                return refreshOrTell(
                  context,
                  () => Future.wait([store.load(force: true), requests.load(force: true)]),
                  gotFresh: () => store.isFresh,
                );
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  if (me != null) ...[
                    const ProfileRequestBanner(),
                    _MyDetailsCard(me: me),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  _RatingSummary(profile: profile),
                  const SizedBox(height: AppSpacing.lg),
                  SectionTitle(
                    'Recent reviews',
                    actionLabel: profile.recentReviews.length > 2 ? 'See all' : null,
                    onAction: profile.recentReviews.length > 2 ? () => context.push('/reviews') : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (profile.recentReviews.isEmpty) ...[
                    Text(
                      'No reviews yet. They appear here after customers rate your work.',
                      style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  for (final review in profile.recentReviews.take(2)) ...[
                    _ReviewCard(review: review),
                    const SizedBox(height: AppSpacing.sm + 4),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  const _GroupLabel('My work'),
                  PartnerCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        if (me != null) ...[
                          _MenuRow(
                            label: 'Edit my details and skills',
                            icon: Icons.edit_outlined,
                            onTap: () => context.push('/profile/edit'),
                          ),
                          const Divider(height: 1),
                        ],
                        _MenuRow(
                          label: me != null ? 'My skills and area' : 'Skills and service area',
                          icon: Icons.handyman_outlined,
                          onTap: () => context.push('/skills-area?from=profile'),
                        ),
                        const Divider(height: 1),
                        _MenuRow(
                          label: 'Work hours',
                          icon: Icons.schedule,
                          onTap: () => context.push('/availability?from=profile'),
                        ),
                        const Divider(height: 1),
                        _MenuRow(
                          label: 'My documents',
                          icon: Icons.description_outlined,
                          onTap: () => context.push('/kyc?from=profile'),
                        ),
                        const Divider(height: 1),
                        _MenuRow(
                          label: 'Reviews',
                          icon: Icons.star_outline,
                          onTap: () => context.push('/reviews'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _GroupLabel('Support and app'),
                  PartnerCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _MenuRow(label: 'Help and support', icon: Icons.support_agent, onTap: () => showHelpSheet(context)),
                        const Divider(height: 1),
                        _MenuRow(
                          label: 'Settings and policies',
                          icon: Icons.settings_outlined,
                          onTap: () => context.push('/settings'),
                        ),
                        const Divider(height: 1),
                        _MenuRow(
                          label: 'Log out',
                          icon: Icons.logout,
                          color: AppColors.error,
                          chevron: false,
                          onTap: () => _confirmLogout(context),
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
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final PartnerProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.secondary,
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.primary,
            child: Text(
              profile.initials,
              style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const SizedBox(height: 4),
                if (profile.isVerified)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check, size: 16, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text(
                          'Verified partner',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary),
                        ),
                      ],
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

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.profile});

  final PartnerProfile profile;

  @override
  Widget build(BuildContext context) {
    final maxCount = profile.starCounts.fold<int>(0, (a, b) => a > b ? a : b);
    return PartnerCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                profile.rating.toStringAsFixed(1),
                style: GoogleFonts.poppins(fontSize: 40, fontWeight: FontWeight.w700, color: AppColors.primary),
              ),
              _Stars(count: profile.rating.round(), size: 16),
              const SizedBox(height: 4),
              Text(
                '${profile.reviewCount} reviews',
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < 5; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          child: Text(
                            '${5 - i}',
                            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: maxCount == 0 ? 0 : profile.starCounts[i] / maxCount,
                              minHeight: 8,
                              color: AppColors.accent,
                              backgroundColor: AppColors.border.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ],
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

class _Stars extends StatelessWidget {
  const _Stars({required this.count, this.size = 14});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Icon(i < count ? Icons.star : Icons.star_border, size: size, color: AppColors.accent),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    return PartnerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${review.customer} · ${review.service}',
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
              ),
              _Stars(count: review.stars),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            review.comment,
            style: GoogleFonts.inter(fontSize: 14, height: 1.45, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.label, required this.onTap, this.icon, this.color, this.chevron = true});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: icon != null ? Icon(icon, color: color ?? AppColors.secondary) : null,
      title: Text(
        label,
        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w500, color: color ?? AppColors.textPrimary),
      ),
      trailing: chevron ? const Icon(Icons.chevron_right, color: AppColors.textSecondary) : null,
    );
  }
}

/// Real details from the admin panel's professionals record (read only for now).
class _MyDetailsCard extends StatelessWidget {
  const _MyDetailsCard({required this.me});

  final MyProfile me;

  @override
  Widget build(BuildContext context) {
    final experience = me.experienceYears;
    final skillText = me.skills.isNotEmpty
        ? null
        : me.skillIdCount > 0
            ? '${me.skillIdCount} skill${me.skillIdCount == 1 ? '' : 's'} set by CoreCraft'
            : 'No skills added yet';
    final rows = <(IconData, String, String)>[
      (Icons.phone_outlined, 'Phone', me.phone),
      if (me.email != null) (Icons.mail_outline, 'Email', me.email!),
      if (me.city != null) (Icons.location_on_outlined, 'City', me.city!),
      if (experience != null) (Icons.work_outline, 'Experience', '$experience year${experience == 1 ? '' : 's'}'),
      if (me.workingSummary != null) (Icons.schedule, 'Working hours', me.workingSummary!),
      (Icons.description_outlined, 'Documents', me.documentCount == 0 ? 'None uploaded' : '${me.documentCount} on file'),
    ];
    return PartnerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('My details'),
          const SizedBox(height: AppSpacing.sm),
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 104,
                    child: Text(label, style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text('Skills', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          if (skillText != null)
            Text(skillText, style: GoogleFonts.inter(fontSize: 14, color: AppColors.textPrimary))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final skill in me.skills)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Text(
                      skill,
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.primary),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Small grey heading above a group of menu rows ("MY WORK").
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: AppSpacing.sm),
        child: Text(
          text.toUpperCase(),
          style: GoogleFonts.inter(fontSize: 12.5, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
        ),
      );
}

/// All reviews (the latest 20 visible ones from the server) with the star breakdown.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = getIt<MyProfileStore>();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final profile = ProfileRatingsScreen._merge(store.profile, store.ratings);
        return Scaffold(
          body: Column(
            children: [
              StepHeader(title: 'Reviews', onBack: () => context.pop()),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => refreshOrTell(context, () => store.load(force: true), gotFresh: () => store.isFresh),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      _RatingSummary(profile: profile),
                      const SizedBox(height: AppSpacing.lg),
                      if (profile.recentReviews.isEmpty)
                        Text(
                          'No reviews yet. They appear here after customers rate your work.',
                          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                        ),
                      for (final review in profile.recentReviews) ...[
                        _ReviewCard(review: review),
                        const SizedBox(height: AppSpacing.sm + 4),
                      ],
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
