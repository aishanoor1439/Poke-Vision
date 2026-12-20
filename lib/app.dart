import 'package:flutter/material.dart';
import 'core/routes.dart';
import 'core/theme/app_theme.dart';

class PiekieVisionApp extends StatelessWidget {
  const PiekieVisionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Poke\u2019Vision',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.splash,
      routes: AppRoutes.table,
    );
  }
}