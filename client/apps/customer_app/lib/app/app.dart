import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/repositories/booking_repository.dart';
import '../data/repositories/catalogue_repository.dart';
import '../data/repositories/customer_repository.dart';
import '../data/repositories/enquiry_repository.dart';
import 'di.dart';
import 'router.dart';

class CustomerApp extends StatelessWidget {
  const CustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<CatalogueRepository>(
          create: (_) => getIt<CatalogueRepository>(),
        ),
        RepositoryProvider<BookingRepository>(
          create: (_) => getIt<BookingRepository>(),
        ),
        RepositoryProvider<CustomerRepository>(
          create: (_) => getIt<CustomerRepository>(),
        ),
        RepositoryProvider<EnquiryRepository>(
          create: (_) => getIt<EnquiryRepository>(),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (_) => getIt<AuthBloc>(),
          ),
        ],
        child: MaterialApp.router(
          title: 'CoreCraft',
          theme: AppTheme.build(AppThemeVariant.customer),
          routerConfig: customerRouter,
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
  }
}
