import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/widgets/partner_ui.dart';

/// First screen: shows the brand while asking the server who is logged in (GET /auth/me).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    context.read<AuthBloc>().add(const AuthCheckStatus());
  }

  @override
  Widget build(BuildContext context) {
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
