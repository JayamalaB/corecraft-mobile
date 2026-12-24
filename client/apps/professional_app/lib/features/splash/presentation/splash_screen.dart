import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../app_status/app_status.dart';
import '../../help/help_sheet.dart';

/// First screen: shows the brand while it checks the app status (maintenance, required
/// update — set in the admin panel) and then asks the server who is logged in (GET /auth/me).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  AppBlock? _block;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final block = await checkAppStatus(getIt<Dio>(), onApp: getIt<SupportInfo>().setFromApp);
    if (!mounted) return;
    if (block != null) {
      setState(() => _block = block);
      return;
    }
    setState(() => _block = null);
    context.read<AuthBloc>().add(const AuthCheckStatus());
  }

  @override
  Widget build(BuildContext context) {
    final block = _block;
    if (block != null) return _BlockedView(block: block, onRetry: _start);
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          // TODO(phase-1): use GET /professional/me to open Registration for new partners.
          context.go('/dashboard');
        } else if (state is AuthUnauthenticated || state is AuthError) {
          context.go('/login');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.secondary,
        body: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              const CoreCraftLogo(size: 96),
              const SizedBox(height: AppSpacing.lg),
              const CoreCraftWordmark(fontSize: 40),
              const SizedBox(height: AppSpacing.md),
              const PillTag(label: 'Partner app', fontSize: 15),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Trust is our Core',
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontStyle: FontStyle.italic,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const Spacer(flex: 3),
              SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the app when the CoreCraft team switched on maintenance mode, or when
/// this version is older than the minimum and an update is forced.
class _BlockedView extends StatelessWidget {
  const _BlockedView({required this.block, required this.onRetry});

  final AppBlock block;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final maintenance = block.reason == AppBlockReason.maintenance;
    final contact = [
      if (block.supportPhone != null) 'Call ${block.supportPhone}',
      if (block.supportEmail != null) block.supportEmail!,
      if (block.supportHours != null) block.supportHours!,
    ].join(' · ');
    return Scaffold(
      backgroundColor: AppColors.secondary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              const Spacer(flex: 2),
              Icon(maintenance ? Icons.build_circle_outlined : Icons.system_update, size: 72, color: Colors.white),
              const SizedBox(height: AppSpacing.lg),
              Text(
                maintenance ? "We'll be back soon" : 'Please update the app',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                maintenance
                    ? 'CoreCraft is under maintenance. Please try again in a little while.'
                    : 'This version of the Partner app is no longer supported. Please install the latest version.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 15, height: 1.5, color: Colors.white.withValues(alpha: 0.9)),
              ),
              if (contact.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Need help? $contact',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 14, color: Colors.white.withValues(alpha: 0.8)),
                ),
              ],
              const Spacer(flex: 3),
              // TODO(store): open the Play Store / App Store page once the app is published.
              PartnerButton(label: 'Try again', orange: true, onPressed: onRetry),
              const SizedBox(height: AppSpacing.sm),
              const ContactSupportButton(color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}
