import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'di.dart';
import 'router.dart';

class ProfessionalApp extends StatelessWidget {
  const ProfessionalApp({super.key});

  @override
  Widget build(BuildContext context) {
    // One AuthBloc for the whole app: Splash, Login and Profile all share the login state.
    return BlocProvider<AuthBloc>(
      create: (_) => getIt<AuthBloc>(),
      child: MaterialApp.router(
        title: 'CoreCraft Partner',
        theme: AppTheme.build(AppThemeVariant.professional),
        routerConfig: professionalRouter,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
