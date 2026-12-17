import 'package:flutter/material.dart';

class AppTheme {
  static const Color primaryBlue = Color(0xFF0381FE);
  static const Color samsungBlack = Color(0xFF000000);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryBlue,
        brightness: Brightness.light,
        surface: const Color(0xFFFBFBFF),
      ),
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: const Color(0xFFF4F4F4),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: Colors.white,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white.withAlpha(240),
        indicatorColor: primaryBlue.withAlpha(40),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryBlue,
        brightness: Brightness.dark,
        surface: const Color(0xFF121212),
      ),
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: const Color(0xFF0D0D0D),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: Colors.white.withAlpha(8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.black.withAlpha(220),
        indicatorColor: primaryBlue.withAlpha(60),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
