import 'package:flutter/material.dart';

/// Paleta de marca (DESIGN.md del backend CRISOY).
abstract final class Marca {
  static const oro = Color(0xFFF5C211);
  static const verde = Color(0xFF0D3B23);
  static const verdeVivo = Color(0xFF17573A);
  static const crema = Color(0xFFFBF6E8);
  static const tomate = Color(0xFFD4291E);
  static const tinta = Color(0xFF1D2A20);
  static const tintaSuave = Color(0xFF4A5A4D);
}

ThemeData temaCrisoy() {
  final esquema = ColorScheme.fromSeed(
    seedColor: Marca.verde,
    primary: Marca.verde,
    secondary: Marca.oro,
    onSecondary: Marca.tinta,
    error: Marca.tomate,
    surface: Colors.white,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: esquema);
  return base.copyWith(
    scaffoldBackgroundColor: Marca.crema,
    appBarTheme: const AppBarTheme(
      backgroundColor: Marca.verde,
      foregroundColor: Colors.white,
      centerTitle: false,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Marca.verde.withValues(alpha: 0.08)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Marca.oro,
      foregroundColor: Marca.tinta,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
