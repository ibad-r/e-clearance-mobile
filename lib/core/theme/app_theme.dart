import 'package:flutter/material.dart';

class AppTheme {
  static const primary = Color(0xFF2B5FD9);
  static const background = Color(0xFFF4F7FB);
  static const textDark = Color(0xFF0F172A);
  static const textMuted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  static const infoBg = Color(0xFFEAF0FD);
  static const danger = Color(0xFFDC2626);

  /// Shared input style. The hint is smaller (13) and subtler than the typed text.
  static InputDecorationTheme _inputTheme({
    required Color fill,
    required Color borderColor,
    required Color hint,
  }) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      hintStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: hint,
      ),
      border: b(borderColor),
      enabledBorder: b(borderColor),
      focusedBorder: b(primary, 1.5),
      errorBorder: b(danger),
      focusedErrorBorder: b(danger, 1.5),
    );
  }

  static ThemeData light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Plus Jakarta Sans',
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: background,
    inputDecorationTheme: _inputTheme(
      fill: Colors.white,
      borderColor: border,
      hint: textMuted,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: infoBg,
    ),
  );

  static ThemeData dark = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Plus Jakarta Sans',
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF6B96FF),
      brightness: Brightness.dark,
      primary: const Color(0xFF6B96FF),
      surface: const Color(0xFF171E29),
    ),
    scaffoldBackgroundColor: const Color(0xFF0F141C),
    inputDecorationTheme: _inputTheme(
      fill: const Color(0xFF171E29),
      borderColor: const Color(0xFF273144),
      hint: const Color(0xFF9AA6B8),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Color(0xFF171E29),
      indicatorColor: Color(0xFF1B2A4D),
    ),
  );
}
