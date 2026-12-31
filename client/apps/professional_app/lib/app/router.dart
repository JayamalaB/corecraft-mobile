import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../features/account/account_gate.dart';
import '../features/availability/presentation/availability_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/earnings/presentation/earnings_screen.dart';
import '../features/job_execution/presentation/job_execution_screen.dart';
import '../features/join/join_screen.dart';
import '../features/kyc/presentation/kyc_screen.dart';
import '../features/login/presentation/login_screen.dart';
import '../features/my_jobs/presentation/my_jobs_screen.dart';
import '../features/profile_edit/edit_profile_screen.dart';
import '../features/profile_ratings/presentation/profile_ratings_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/skills_area/presentation/skills_area_screen.dart';
import '../features/splash/presentation/splash_screen.dart';

final GoRouter professionalRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (_, __) => const SplashScreen(),
    ),
    GoRoute(
      path: '/login',
      // LoginScreen decides where to go after login (Dashboard, or Join when joining).
      builder: (_, __) => const LoginScreen(),
    ),
    GoRoute(
      // A new partner joins after the OTP login (2 steps), then waits for approval.
      path: '/join',
      builder: (_, __) => const JoinScreen(),
    ),
    // Old address of the 4-step demo registration.
    GoRoute(path: '/registration', redirect: (_, __) => '/join'),
    GoRoute(
      path: '/kyc',
      builder: (_, __) => const KycScreen(),
    ),
    GoRoute(
      path: '/skills-area',
      builder: (_, __) => const SkillsAreaScreen(),
    ),
    GoRoute(
      path: '/availability',
      builder: (_, __) => const AvailabilityScreen(),
    ),
    GoRoute(
      path: '/reviews',
      builder: (_, __) => const ReviewsScreen(),
    ),
    GoRoute(
      // Edit details and skills → sent to the CoreCraft team for approval.
      path: '/profile/edit',
      builder: (_, __) => const EditProfileScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (_, __) => const SettingsScreen(),
    ),
    GoRoute(
      // Terms, Privacy, Cancellation, Refund: the admin panel's content pages.
      path: '/page/:key',
      builder: (_, state) => ContentPageScreen(pageKey: state.pathParameters['key']!),
    ),
    GoRoute(
      path: '/job-execution/:id',
      builder: (_, state) => JobExecutionScreen(jobId: state.pathParameters['id']!),
    ),
    StatefulShellRoute.indexedStack(
      // Partners who can't work yet (no record, under review, rejected) see a status screen.
      builder: (context, state, shell) => AccountGate(child: _ProfessionalShell(shell: shell)),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/dashboard',
              builder: (_, __) => const DashboardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/my-jobs',
              builder: (_, __) => const MyJobsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/earnings',
              builder: (_, __) => const EarningsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile-ratings',
              builder: (_, __) => const ProfileRatingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class _ProfessionalShell extends StatelessWidget {
  const _ProfessionalShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    // Bottom tabs styled like the mock: white bar, top border, blue active icon and label.
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.surface,
            indicatorColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            height: 72,
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                size: 26,
                color: states.contains(WidgetState.selected) ? AppColors.secondary : AppColors.textSecondary,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => GoogleFonts.inter(
                fontSize: 13,
                fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
                color: states.contains(WidgetState.selected) ? AppColors.secondary : AppColors.textSecondary,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: shell.goBranch,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work), label: 'Jobs'),
              NavigationDestination(icon: Icon(Icons.currency_rupee), label: 'Earnings'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}
