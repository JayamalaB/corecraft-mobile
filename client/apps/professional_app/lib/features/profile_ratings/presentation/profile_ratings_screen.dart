import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../account/account_gate.dart';
import '../../help/help_sheet.dart';
import '../../my_profile/my_profile_store.dart';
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
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => _buildFor(context, _merge(store.profile, store.ratings), store.profile),
    );
  }

  Widget _buildFor(BuildContext context, PartnerProfile profile, MyProfile? me) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _ProfileHeader(profile: profile),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (me != null) ...[
                  _MyDetailsCard(me: me),
                  const SizedBox(height: AppSpacing.lg),
                ],
                _RatingSummary(profile: profile),
                const SizedBox(height: AppSpacing.lg),
                const SectionTitle('Recent reviews'),
                const SizedBox(height: AppSpacing.sm),
                if (profile.recentReviews.isEmpty) ...[
                  Text(
                    'No reviews yet. They appear here after customers rate your work.',
                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                for (final review in profile.recentReviews) ...[
                  _ReviewCard(review: review),
                  const SizedBox(height: AppSpacing.sm + 4),
                ],
                const SizedBox(height: AppSpacing.xs),
                PartnerCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _MenuRow(
                        label: me != null ? 'My skills and area' : 'Skills and service area',
                        onTap: () => context.push('/skills-area?from=profile'),
                      ),
                      const Divider(height: 1),
                      _MenuRow(label: 'Availability', onTap: () => context.push('/availability?from=profile')),
                      const Divider(height: 1),
                      _MenuRow(
                        // Real records only have documents (no bank account field yet).
                        label: me != null ? 'My documents' : 'Documents and bank account',
                        onTap: () => context.push('/kyc?from=profile'),
                      ),
                      const Divider(height: 1),
                      _MenuRow(label: 'Help and support', icon: Icons.support_agent, onTap: () => showHelpSheet(context)),
                      const Divider(height: 1),
                      _MenuRow(
                        label: 'Log out',
                        icon: Icons.logout,
                        color: AppColors.error,
                        onTap: () => _confirmLogout(context),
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final PartnerProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.secondary,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 24),
      child: Row(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.primary,
            child: Text(
              profile.initials,
              style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const SizedBox(height: 6),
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
          Material(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              // TODO(phase-4): open the notifications list.
              onTap: () {},
              child: SizedBox.square(
                dimension: 48,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.notifications_none, color: Colors.white),
                    if (profile.hasUnreadNotifications)
                      Positioned(
                        top: 12,
                        right: 13,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                        ),
                      ),
                  ],
                ),
              ),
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
  const _MenuRow({required this.label, required this.onTap, this.icon, this.color});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: icon != null ? Icon(icon, color: color) : null,
      title: Text(
        label,
        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w500, color: color ?? AppColors.textPrimary),
      ),
      trailing: icon == null ? const Icon(Icons.chevron_right, color: AppColors.textSecondary) : null,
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
