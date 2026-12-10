import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'router.dart';

class CustomerApp extends StatelessWidget {
  const CustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'CoreCraft',
      theme: AppTheme.build(AppThemeVariant.customer),
      routerConfig: customerRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
