import 'package:flutter/material.dart';

import 'design.dart';
import 'models/browser_settings.dart';

ThemeData buildShubkaTheme(Brightness brightness, AccentColor accent) {
  final isLight = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent.seed,
    brightness: brightness,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    splashFactory: InkSparkle.splashFactory,
  );

  final textTheme = base.textTheme.apply(
    bodyColor: isLight ? const Color(0xFF16121F) : Colors.white,
    displayColor: isLight ? const Color(0xFF16121F) : Colors.white,
  );

  return base.copyWith(
    textTheme: textTheme,
    scaffoldBackgroundColor:
        isLight ? ShubkaDesign.lightBg : ShubkaDesign.darkBg,
    canvasColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: isLight ? Colors.black87 : Colors.white),
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: isLight ? Colors.black87 : Colors.white,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: isLight ? Colors.white : ShubkaDesign.darkSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: ShubkaDesign.brLg),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: isLight ? Colors.black54 : ShubkaDesign.textSecondaryDark,
      textColor: isLight ? Colors.black87 : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: ShubkaDesign.brMd),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      minVerticalPadding: 10,
    ),
    dividerTheme: DividerThemeData(
      color: (isLight ? Colors.black : Colors.white).withValues(alpha: 0.08),
      space: 1,
      thickness: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: isLight
          ? Colors.white.withValues(alpha: 0.9)
          : Colors.black.withValues(alpha: 0.32),
      hintStyle: TextStyle(
        color: (isLight ? Colors.black : Colors.white).withValues(alpha: 0.45),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: isLight ? 0.7 : 0.12),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: isLight ? 0.7 : 0.12),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : (isLight ? Colors.white : Colors.white70),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : Colors.white.withValues(alpha: 0.16),
      ),
      trackOutlineColor: WidgetStateProperty.all(
        Colors.white.withValues(alpha: 0.16),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.18),
      thumbColor: Colors.white,
      overlayColor: scheme.primary.withValues(alpha: 0.2),
      trackHeight: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isLight
          ? const Color(0xFF241F33)
          : Colors.black.withValues(alpha: 0.85),
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: ShubkaDesign.brMd),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: isLight ? Colors.white : ShubkaDesign.darkSurfaceAlt,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: ShubkaDesign.brLg),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearMinHeight: 3,
      linearTrackColor: Colors.white.withValues(alpha: 0.12),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: ShubkaDesign.brLg),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: ShubkaDesign.brMd),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: isLight ? scheme.primary : Colors.white,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.06),
        ),
        foregroundColor: WidgetStateProperty.all(
          isLight ? Colors.black87 : Colors.white,
        ),
        side: WidgetStateProperty.all(
          BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    ),
  );
}
