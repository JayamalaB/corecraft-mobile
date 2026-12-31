import 'dart:async';

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/offline_cache.dart';
import '../../shared/refresh.dart';
import '../../shared/widgets/partner_ui.dart';
import '../enquiries/enquiries_store.dart';
import '../help/help_sheet.dart';
import '../jobs/domain/jobs_store.dart';
import '../my_profile/my_profile_store.dart';
import '../profile_edit/profile_request.dart';

/// Logs out and forgets this partner's data, then opens Login.
void signOut(BuildContext context) {
  context.read<AuthBloc>().add(const AuthLogout());
  getIt<MyProfileStore>().clear();
  getIt<JobsStore>().clear();
  getIt<EnquiriesStore>().clear();
  getIt<ProfileRequestStore>().clear();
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

  /// Back in the app after a while: reload what was already loaded, quietly.
  void _reloadQuietly() {
    if (_store.state != MyProfileState.idle) unawaited(_store.load(force: true));
    final jobs = getIt<JobsStore>();
    if (jobs.state != JobsLoadState.idle) unawaited(jobs.load(force: true));
    final enquiries = getIt<EnquiriesStore>();
    if (enquiries.state != EnquiriesLoadState.idle) unawaited(enquiries.load(force: true));
    final requests = getIt<ProfileRequestStore>();
    if (requests.state != ProfileRequestState.idle) unawaited(requests.load(force: true));
  }

  Future<void> _checkAgain(BuildContext context) =>
      refreshOrTell(context, () => _store.load(force: true), gotFresh: () => _store.isFresh);

  @override
  Widget build(BuildContext context) {
    return RefreshOnResume(
      onResume: _reloadQuietly,
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final access = _store.access;
          if (access != AccountAccess.checking) _shown = access;
          return _buildFor(context, _shown);
        },
      ),
    );
  }

  Widget _buildFor(BuildContext context, AccountAccess access) {
    return switch (access) {
      AccountAccess.open || AccountAccess.suspended || AccountAccess.checking => widget.child,
      _ => AccountStatusView(
          access: access,
          checking: _store.state == MyProfileState.loading,
          onCheckAgain: () => _checkAgain(context),
          onRefresh: () => _checkAgain(context),
          onLogOut: () => signOut(context),
          onJoin: () => context.go('/join'),
          // Under review / not approved: add or fix document photos (My documents).
          onDocuments: () => context.push('/kyc?from=profile'),
          missingPhotos: _store.profile?.documents.where((d) => !d.hasFile).length ?? 0,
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
    this.onDocuments,
    this.missingPhotos = 0,
    this.checking = false,
    this.onRefresh,
  });

  /// Pull down to check again (same as the button); null = no pull.
  final Future<void> Function()? onRefresh;

  final AccountAccess access;
  final VoidCallback onCheckAgain;
  final VoidCallback onLogOut;

  /// Opens the join form; shown only to numbers without a partner account.
  final VoidCallback? onJoin;

  /// Opens My documents (add or replace photos); shown while under review or not approved.
  final VoidCallback? onDocuments;

  /// How many of the partner's documents have no photo yet.
  final int missingPhotos;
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
    final content = Padding(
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
              if (onDocuments != null && (access == AccountAccess.underReview || access == AccountAccess.rejected)) ...[
                if (missingPhotos > 0) ...[
                  Text(
                    missingPhotos == 1
                        ? '1 document has no photo yet. Add it so the team can check it faster.'
                        : '$missingPhotos documents have no photo yet. Add them so the team can check them faster.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB45309)),
                  ),
                  const SizedBox(height: AppSpacing.sm + 4),
                  PartnerButton(label: 'Add document photos', orange: true, onPressed: onDocuments),
                ] else
                  OutlinedButton(onPressed: onDocuments, child: const Text('My documents')),
                const SizedBox(height: AppSpacing.sm),
              ],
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
    );
    final refresh = onRefresh;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: refresh == null
            ? content
            // Pullable, and still fills the screen (the Spacers need a full height).
            : RefreshIndicator(
                onRefresh: refresh,
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(child: content),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
