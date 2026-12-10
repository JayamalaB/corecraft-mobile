import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'router.dart';

class ProfessionalApp extends StatelessWidget {
  const ProfessionalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'CoreCraft Partner',
      theme: AppTheme.build(AppThemeVariant.professional),
      routerConfig: professionalRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
