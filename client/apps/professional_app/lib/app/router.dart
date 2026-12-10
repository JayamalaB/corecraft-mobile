import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/availability/presentation/availability_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/earnings/presentation/earnings_screen.dart';
import '../features/job_execution/presentation/job_execution_screen.dart';
import '../features/job_request/presentation/job_request_screen.dart';
import '../features/kyc/presentation/kyc_screen.dart';
import '../features/my_jobs/presentation/my_jobs_screen.dart';
import '../features/profile_ratings/presentation/profile_ratings_screen.dart';
import '../features/registration/presentation/registration_screen.dart';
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
      path: '/registration',
      builder: (_, __) => const RegistrationScreen(),
    ),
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
      path: '/job-request',
      builder: (_, __) => const JobRequestScreen(),
    ),
    GoRoute(
      path: '/job-execution',
      builder: (_, __) => const JobExecutionScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _ProfessionalShell(shell: shell),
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
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: shell.goBranch,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work), label: 'Jobs'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Earnings'),
          NavigationDestination(icon: Icon(Icons.person_outlined), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
