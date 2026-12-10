import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/address/presentation/address_screen.dart';
import '../features/bookings/presentation/bookings_screen.dart';
import '../features/catalogue/presentation/catalogue_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/payment/presentation/payment_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/quotation/presentation/quotation_screen.dart';
import '../features/review/presentation/review_screen.dart';
import '../features/service_request/presentation/service_request_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/support/presentation/support_screen.dart';

final GoRouter customerRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (_, __) => const SplashScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (_, __) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/catalogue',
      builder: (_, __) => const CatalogueScreen(),
    ),
    GoRoute(
      path: '/service-request',
      builder: (_, __) => const ServiceRequestScreen(),
    ),
    GoRoute(
      path: '/address',
      builder: (_, __) => const AddressScreen(),
    ),
    GoRoute(
      path: '/quotation',
      builder: (_, __) => const QuotationScreen(),
    ),
    GoRoute(
      path: '/payment',
      builder: (_, __) => const PaymentScreen(),
    ),
    GoRoute(
      path: '/review',
      builder: (_, __) => const ReviewScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _CustomerShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, __) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/bookings',
              builder: (_, __) => const BookingsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/support',
              builder: (_, __) => const SupportScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (_, __) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class _CustomerShell extends StatelessWidget {
  const _CustomerShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: shell.goBranch,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today), label: 'Bookings'),
          NavigationDestination(icon: Icon(Icons.headset_mic_outlined), selectedIcon: Icon(Icons.headset_mic), label: 'Help'),
          NavigationDestination(icon: Icon(Icons.person_outlined), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
