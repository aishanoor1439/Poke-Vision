import 'package:flutter/material.dart';
import '../splash/splash_screen.dart';

/// Home is the splash screen in its finished state (cover gone, the two
/// options showing), so there is no separate screen after the splash.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const SplashScreen(skipIntro: true);
}
