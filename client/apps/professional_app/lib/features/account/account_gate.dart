import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/offline_cache.dart';
import '../../shared/widgets/partner_ui.dart';
import '../enquiries/enquiries_store.dart';
import '../help/help_sheet.dart';
import '../jobs/domain/jobs_store.dart';
import '../my_profile/my_profile_store.dart';

/// Logs out and forgets this partner's data, then opens Login.
void signOut(BuildContext context) {
  context.read<AuthBloc>().add(const AuthLogout());
  getIt<MyProfileStore>().clear();
  getIt<JobsStore>().clear();
  getIt<EnquiriesStore>().clear();
  OfflineCache.clear(); // the next partner must never see this one's saved data
  context.go('/login');
}

/// Shows the app's tabs only to partners who may use them.
///
/// The CoreCraft team sets each partner's status in the admin panel (guide: pending →
/// active, or rejected / suspended). Partners without a record, under review or rejected
/// see a status screen instead of the tabs. Suspended partners keep the tabs (to see their
/// jobs and earnings) but can't go online — see the dashboard.
class AccountGate extends StatefulWidget {
  const AccountGate({super.key, required this.child});

  final Widget child;

  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  final MyProfileStore _store = getIt<MyProfileStore>();

  @override
  void initState() {
    super.initState();
    // After the first frame, so listeners are never notified in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.load());
  }

  /// The last known answer, kept while "Check again" reloads (so the tabs don't flash).
  AccountAccess _shown = AccountAccess.checking;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final access = _store.access;
        if (access != AccountAccess.checking) _shown = access;
        return _buildFor(context, _shown);
      },
    );
  }

  Widget _buildFor(BuildContext context, AccountAccess access) {
    return switch (access) {
      AccountAccess.open || AccountAccess.suspended || AccountAccess.checking => widget.child,
      _ => AccountStatusView(
          access: access,
          checking: _store.state == MyProfileState.loading,
          onCheckAgain: () => _store.load(force: true),
          onLogOut: () => signOut(context),
          onJoin: () => context.go('/join'),
        ),
    };
  }
}

/// Full-screen message for a partner who can't use the app yet.
class AccountStatusView extends StatelessWidget {
  const AccountStatusView({
    super.key,
    required this.access,
    required this.onCheckAgain,
    required this.onLogOut,
    this.onJoin,
    this.checking = false,
  });

  final AccountAccess access;
  final VoidCallback onCheckAgain;
  final VoidCallback onLogOut;

  /// Opens the join form; shown only to numbers without a partner account.
  final VoidCallback? onJoin;
  final bool checking;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String title, String message) = switch (access) {
      AccountAccess.underReview => (
          Icons.hourglass_top_rounded,
          'Your account is under review',
          'The CoreCraft team is checking your details and documents. '
              'You can start receiving jobs as soon as your account is approved.',
        ),
      AccountAccess.rejected => (
          Icons.cancel_outlined,
          'Your application was not approved',
          'Please contact the CoreCraft team to find out why and what you can do next.',
        ),
      _ => (
          Icons.person_search_outlined,
          'No partner account for this number',
          'There is no CoreCraft partner account for this mobile number yet. '
              'Join now: it takes about 2 minutes. If you have already joined, please contact the CoreCraft team.',
        ),
    };
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              Icon(icon, size: 72, color: AppColors.secondary),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.primary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 15, height: 1.5, color: AppColors.textSecondary),
              ),
              const Spacer(flex: 3),
              if (access == AccountAccess.notRegistered && onJoin != null) ...[
                PartnerButton(label: 'Join CoreCraft as a partner', orange: true, onPressed: onJoin),
                const SizedBox(height: AppSpacing.sm),
              ],
              PartnerButton(label: checking ? 'Checking…' : 'Check again', onPressed: checking ? null : onCheckAgain),
              const SizedBox(height: AppSpacing.sm),
              const ContactSupportButton(),
              TextButton(
                onPressed: onLogOut,
                child: Text(
                  'Log out',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.error),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
