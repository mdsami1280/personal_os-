import 'package:flutter/material.dart';

class PlosTheme {
  PlosTheme._();

  static ThemeData light() {
    const bg = Color(0xFFFBFAF6);
    const panel = Color(0xFFF3EFE5);
    const ink = Color(0xFF0E1218);
    const slate = Color(0xFF4A4E58);
    const accent = Color(0xFFB94A1F);
    const forest = Color(0xFF1F5F42);
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.light(
        primary: accent,
        onPrimary: Colors.white,
        secondary: forest,
        onSecondary: Colors.white,
        surface: bg,
        onSurface: ink,
        error: accent,
      ),
      textTheme: _textTheme(ink, slate),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFE5E0D0)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
      dividerColor: const Color(0xFFE5E0D0),
    );
  }

  static ThemeData dark() {
    const bg = Color(0xFF0D1116);
    const panel = Color(0xFF141A22);
    const ink = Color(0xFFE4E1D6);
    const slate = Color(0xFFA9A79A);
    const accent = Color(0xFFE77248);
    const forest = Color(0xFF6BC29A);
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: accent,
        onPrimary: Colors.black,
        secondary: forest,
        onSecondary: Colors.black,
        surface: bg,
        onSurface: ink,
        error: accent,
      ),
      textTheme: _textTheme(ink, slate),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF26303E)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
      dividerColor: const Color(0xFF26303E),
    );
  }

  static TextTheme _textTheme(Color ink, Color slate) => TextTheme(
        displayLarge: TextStyle(color: ink, fontSize: 34, height: 1.1, fontWeight: FontWeight.w500),
        displayMedium: TextStyle(color: ink, fontSize: 26, height: 1.15, fontWeight: FontWeight.w500),
        headlineMedium: TextStyle(color: ink, fontSize: 22, height: 1.2, fontWeight: FontWeight.w600),
        titleLarge: TextStyle(color: ink, fontSize: 18, height: 1.25, fontWeight: FontWeight.w600),
        titleMedium: TextStyle(color: ink, fontSize: 16, height: 1.3, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(color: ink, fontSize: 16, height: 1.45),
        bodyMedium: TextStyle(color: ink, fontSize: 14.5, height: 1.5),
        bodySmall: TextStyle(color: slate, fontSize: 12.5, height: 1.4),
        labelLarge: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w600),
        labelSmall: TextStyle(color: slate, fontSize: 11, letterSpacing: 0.08, fontWeight: FontWeight.w600),
      );
}
