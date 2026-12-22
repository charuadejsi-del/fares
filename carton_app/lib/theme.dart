import 'package:flutter/material.dart';

/// Couleurs de l'application : anthracite et cuivre.
abstract final class C {
  static const ink = Color(0xFF121417);
  static const surface = Color(0xFF1B1E22);
  static const raised = Color(0xFF24282E);
  static const field = Color(0xFF2C3138);
  static const line = Color(0xFF3B414A);
  static const copper = Color(0xFFE8793A);
  static const copperSoft = Color(0xFFF0935A);
  static const onCopper = Color(0xFF1A1005);
  static const text = Color(0xFFF3EFE9);
  static const muted = Color(0xFFABB1B9);
  static const ok = Color(0xFF5CCB95);
  static const bad = Color(0xFFFF8273);
  static const info = Color(0xFF8DB9FF);
}

ThemeData buildTheme() {
  final cs = ColorScheme.fromSeed(seedColor: C.copper, brightness: Brightness.dark).copyWith(
    primary: C.copper,
    onPrimary: C.onCopper,
    primaryContainer: const Color(0xFF4A2A17),
    onPrimaryContainer: const Color(0xFFFFD9C2),
    secondary: C.copperSoft,
    onSecondary: C.onCopper,
    secondaryContainer: const Color(0xFF46301F),
    onSecondaryContainer: const Color(0xFFFFD9C2),
    surface: C.ink,
    onSurface: C.text,
    onSurfaceVariant: C.muted,
    surfaceContainerLowest: C.ink,
    surfaceContainerLow: C.surface,
    surfaceContainer: C.surface,
    surfaceContainerHigh: C.raised,
    surfaceContainerHighest: C.field,
    outline: C.line,
    outlineVariant: const Color(0xFF2E333A),
    error: C.bad,
    onError: C.onCopper,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: cs, fontFamily: 'Plex');
  final r14 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const label = TextStyle(fontFamily: 'Plex', fontSize: 15, fontWeight: FontWeight.w600);
  return base.copyWith(
    scaffoldBackgroundColor: C.ink,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.ink,
      foregroundColor: C.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Plex', fontSize: 20, fontWeight: FontWeight.w700, color: C.text),
    ),
    cardTheme: CardThemeData(
      color: C.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.field,
      labelStyle: const TextStyle(color: C.muted),
      floatingLabelStyle: const TextStyle(color: C.copperSoft),
      border: UnderlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: UnderlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: UnderlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.copper, width: 1.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48), shape: r14, textStyle: label)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: C.text,
            side: const BorderSide(color: C.line),
            shape: r14,
            textStyle: label)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.surface,
      indicatorColor: C.copper,
      height: 70,
      iconTheme: WidgetStateProperty.resolveWith((s) =>
          IconThemeData(color: s.contains(WidgetState.selected) ? C.onCopper : C.muted, size: 24)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontFamily: 'Plex',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? C.copperSoft : C.muted)),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: C.surface,
      indicatorColor: C.copper,
      selectedIconTheme: IconThemeData(color: C.onCopper),
      unselectedIconTheme: IconThemeData(color: C.muted),
      selectedLabelTextStyle: TextStyle(fontFamily: 'Plex', color: C.copperSoft, fontWeight: FontWeight.w700),
      unselectedLabelTextStyle: TextStyle(fontFamily: 'Plex', color: C.muted),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFF2E333A), thickness: 1),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.field,
      contentTextStyle: TextStyle(fontFamily: 'Plex', color: C.text),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.copper, linearTrackColor: C.field),
  );
}
