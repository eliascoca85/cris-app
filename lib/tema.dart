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
  static const fondo = Color(0xFFF5F7F2);
  static const superficie = Color(0xFFFAFCF8);
  static const borde = Color(0xFFD2DCCF);
  static const verdeSuave = Color(0xFFE7EFE3);
  static const ambar = Color(0xFF805611);

  /// Luz arriba a la izquierda; profundidad moderada en listas de trabajo.
  static const relieve = [
    BoxShadow(color: Color(0x10273F29), offset: Offset(3, 4), blurRadius: 12),
    BoxShadow(color: Colors.white, offset: Offset(-3, -3), blurRadius: 10),
  ];
}

Duration duracionUI(BuildContext context, [int milisegundos = 200]) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: milisegundos);

ThemeData temaCrisoy() {
  final esquema = ColorScheme.fromSeed(
    seedColor: Marca.verde,
    primary: Marca.verde,
    onPrimary: Colors.white,
    secondary: Marca.oro,
    onSecondary: Marca.tinta,
    secondaryContainer: Marca.verdeSuave,
    onSecondaryContainer: Marca.verde,
    error: Marca.tomate,
    surface: Colors.white,
    onSurface: Marca.tinta,
    onSurfaceVariant: Marca.tintaSuave,
    outline: Marca.borde,
    outlineVariant: Marca.borde,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: esquema);
  final texto = base.textTheme.apply(bodyColor: Marca.tinta, displayColor: Marca.tinta);
  return base.copyWith(
    scaffoldBackgroundColor: Marca.fondo,
    textTheme: texto.copyWith(
      titleLarge: texto.titleLarge!.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.4,
      ),
      titleMedium: texto.titleMedium!.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      bodyLarge: texto.bodyLarge!.copyWith(fontSize: 16, height: 1.45),
      bodyMedium: texto.bodyMedium!.copyWith(fontSize: 14, height: 1.45),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Marca.fondo,
      foregroundColor: Marca.verde,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      toolbarHeight: 64,
    ),
    cardTheme: CardThemeData(
      color: Marca.superficie,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Marca.superficie,
      labelStyle: const TextStyle(color: Marca.tintaSuave),
      hintStyle: const TextStyle(color: Marca.tintaSuave),
      floatingLabelStyle: const TextStyle(color: Marca.verde, fontWeight: FontWeight.w600),
      prefixIconColor: Marca.tintaSuave,
      suffixIconColor: Marca.tintaSuave,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Marca.borde),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Marca.borde),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Marca.verdeVivo, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Marca.tomate),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Marca.tomate, width: 2),
      ),
      helperMaxLines: 3,
      errorMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: texto.labelLarge!.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: Marca.borde),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Marca.oro,
      foregroundColor: Marca.tinta,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Marca.verde,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Marca.oro,
      elevation: 0,
      height: 80,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => texto.labelMedium!.copyWith(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? Marca.oro : Colors.white,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? Marca.verde : Colors.white,
          size: 24,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Marca.verde,
      indicatorColor: Marca.oro,
      selectedIconTheme: const IconThemeData(color: Marca.verde),
      unselectedIconTheme: const IconThemeData(color: Colors.white),
      selectedLabelTextStyle: texto.labelLarge!.copyWith(
        color: Marca.oro,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: texto.labelLarge!.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Marca.superficie,
      selectedColor: Marca.verdeSuave,
      side: const BorderSide(color: Marca.borde),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: texto.labelLarge!.copyWith(color: Marca.verde, fontWeight: FontWeight.w500),
      checkmarkColor: Marca.verde,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Marca.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Marca.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Marca.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Marca.verde,
      selectionColor: Marca.oro.withValues(alpha: 0.35),
      selectionHandleColor: Marca.verde,
    ),
    dividerTheme: const DividerThemeData(color: Marca.borde, thickness: 1, space: 24),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Marca.verdeVivo,
      linearTrackColor: Marca.verdeSuave,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
    ),
  );
}
