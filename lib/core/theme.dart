import 'package:flutter/material.dart';

/// Brand tokens from the DUKKANATI brief.
abstract final class Brand {
  static const navy = Color(0xFF14243A);
  static const emerald = Color(0xFF16A085);
  static const emeraldDeep = Color(0xFF0E7A66); // readable text on light
  static const gold = Color(0xFFD6A84B);
  static const softWhite = Color(0xFFF7F9FC);
  static const darkBg = Color(0xFF101827);
  static const darkSurface = Color(0xFF1A2536);
}

/// Spacing / radius tokens.
abstract final class Gap {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const radius = 16.0;
}

enum AppBackground { soft, blue, emerald, sand }

Color _backgroundColor(Brightness brightness, AppBackground background) {
  if (brightness == Brightness.dark) {
    return switch (background) {
      AppBackground.soft => Brand.darkBg,
      AppBackground.blue => const Color(0xFF111D2D),
      AppBackground.emerald => const Color(0xFF10211E),
      AppBackground.sand => const Color(0xFF211E16),
    };
  }
  return switch (background) {
    AppBackground.soft => Brand.softWhite,
    AppBackground.blue => const Color(0xFFEDF3FB),
    AppBackground.emerald => const Color(0xFFECF7F4),
    AppBackground.sand => const Color(0xFFFBF6E8),
  };
}

ThemeData buildTheme(
  Brightness brightness, {
  AppBackground background = AppBackground.soft,
}) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Brand.emerald,
        brightness: brightness,
      ).copyWith(
        primary: dark ? Brand.emerald : Brand.navy,
        onPrimary: dark ? Brand.darkBg : Colors.white,
        secondary: dark ? Brand.emerald : Brand.emeraldDeep,
        tertiary: Brand.gold,
        surface: _backgroundColor(brightness, background),
        onSurface: dark ? const Color(0xFFE8EDF5) : Brand.navy,
        surfaceContainerHighest: dark ? Brand.darkSurface : Colors.white,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: Gap.m),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: Gap.m),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Gap.m,
        vertical: Gap.s + 4,
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
    ),
  );
}

InputDecoration fieldDecoration(
  BuildContext context,
  String label, {
  String? hint,
  Widget? suffix,
}) {
  final scheme = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffix,
    filled: true,
    fillColor: scheme.surfaceContainerHighest,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: scheme.outlineVariant),
    ),
  );
}
