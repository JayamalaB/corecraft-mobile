import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../data/repositories/booking_repository.dart';
import '../data/repositories/customer_repository.dart';
import '../features/bookings/cubit/bookings_cubit.dart';
import '../features/bookings/presentation/booking_detail_screen.dart';
import '../features/bookings/presentation/bookings_screen.dart';
import '../features/catalogue/presentation/catalogue_screen.dart';
import '../features/catalogue/presentation/category_services_screen.dart';
import '../features/catalogue/presentation/search_screen.dart';
import '../features/catalogue/presentation/service_detail_screen.dart';
import '../features/enquiries/presentation/enquiries_screen.dart';
import '../features/home/cubit/home_cubit.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/payment/presentation/payment_screen.dart';
import '../features/profile/presentation/complaints_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/profile_setup_screen.dart';
import '../features/profile/presentation/raise_complaint_screen.dart';
import '../features/profile/presentation/saved_addresses_screen.dart';
import '../features/quotation/presentation/quotation_screen.dart';
import '../features/review/presentation/review_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import 'di.dart';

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
      path: '/profile/setup',
      builder: (_, __) => const ProfileSetupScreen(),
    ),
    GoRoute(
      path: '/profile/addresses',
      builder: (_, __) => const SavedAddressesScreen(),
    ),
    GoRoute(
      path: '/profile/complaints',
      builder: (_, __) => RepositoryProvider.value(
        value: getIt<CustomerRepository>(),
        child: const ComplaintsScreen(),
      ),
    ),
    GoRoute(
      path: '/profile/complaint',
      builder: (_, __) => MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: getIt<CustomerRepository>()),
          RepositoryProvider.value(value: getIt<BookingRepository>()),
        ],
        child: const RaiseComplaintScreen(),
      ),
    ),
    GoRoute(
      path: '/auth/phone',
      builder: (_, __) => const PhoneScreen(),
    ),
    GoRoute(
      path: '/auth/otp',
      builder: (context, state) {
        final sentState = state.extra as AuthOtpSent;
        return OtpScreen(sentState: sentState);
      },
    ),
    GoRoute(
      path: '/catalogue',
      builder: (_, __) => const CatalogueScreen(),
    ),
    GoRoute(
      path: '/search',
      builder: (_, __) => const SearchScreen(),
    ),
    GoRoute(
      path: '/category/:id',
      builder: (_, state) {
        final id = state.pathParameters['id']!;
        final name = state.extra as String? ?? 'Services';
        return CategoryServicesScreen(categoryId: id, categoryName: name);
      },
    ),
    GoRoute(
      path: '/service/:id',
      builder: (_, state) {
        final id = state.pathParameters['id']!;
        return ServiceDetailScreen(serviceId: id);
      },
    ),
    GoRoute(
      path: '/quotation/:id',
      builder: (_, state) {
        final id = state.pathParameters['id']!;
        return QuotationScreen(enquiryId: id);
      },
    ),
    GoRoute(
      path: '/payment/:id',
      builder: (_, state) {
        final id = state.pathParameters['id']!;
        return PaymentScreen(bookingId: id);
      },
    ),
    GoRoute(
      path: '/review/:id',
      builder: (_, state) {
        final id = state.pathParameters['id']!;
        return ReviewScreen(bookingId: id);
      },
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _CustomerShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, __) => BlocProvider(
                create: (_) => getIt<HomeCubit>(),
                child: const HomeScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/bookings',
              builder: (_, __) => BlocProvider(
                create: (_) => getIt<BookingsCubit>(),
                child: const BookingsScreen(),
              ),
            ),
            GoRoute(
              path: '/bookings/:id',
              builder: (_, state) {
                final id = state.pathParameters['id']!;
                return BookingDetailScreen(bookingId: id);
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/enquiries',
              builder: (_, __) => const EnquiriesScreen(),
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
          NavigationDestination(icon: Icon(Icons.request_quote_outlined), selectedIcon: Icon(Icons.request_quote), label: 'Enquiries'),
          NavigationDestination(icon: Icon(Icons.person_outlined), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
