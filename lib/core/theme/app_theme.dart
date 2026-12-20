import 'package:flutter/material.dart';

class AppTheme {
  static const Color orange = Color(0xFFE8451E);
  static const Color pill = Color(0xFFFF8A1F);
  static const Color cream = Color(0xFFFFF4E5);
  static const Color lens = Color(0xFF2F8CFF);

  static const LinearGradient orangeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF2582A), Color(0xFFD63A17)],
  );

  static final ThemeData light = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: orange, primary: orange),
    scaffoldBackgroundColor: cream,
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      backgroundColor: orange,
      foregroundColor: Colors.white,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: orange,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.grey.shade300,
        disabledForegroundColor: Colors.grey.shade600,
        minimumSize: const Size.fromHeight(60),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
    ),
  );
}