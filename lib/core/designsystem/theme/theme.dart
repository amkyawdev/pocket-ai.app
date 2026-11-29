import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';

/// Typography scale for Pocket Studio.
class PsTextStyles {
  PsTextStyles._();

  static const TextStyle display = TextStyle(
    fontSize: 34,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
  );

  static const TextStyle headline = TextStyle(
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );

  static const TextStyle title = TextStyle(
    fontSize: 18,
    height: 1.25,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(fontSize: 15, height: 1.45);

  static const TextStyle caption = TextStyle(
    fontSize: 12.5,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static const TextStyle overline = TextStyle(
    fontSize: 11,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
  );
}

/// Builds the Material 3 [ThemeData] used across Pocket Studio.
ThemeData buildPsTheme({required bool dark}) {
  final isDark = dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.violet,
        brightness: isDark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: AppColors.violet,
        onPrimary: Colors.white,
        secondary: AppColors.violet,
        onSecondary: Colors.white,
        tertiary: AppColors.pink,
        onTertiary: Colors.white,
        error: AppColors.danger,
        onError: Colors.white,
        surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        onSurface: isDark ? AppColors.darkText : AppColors.lightText,
        surfaceContainerHighest: isDark
            ? AppColors.darkSurfaceHigh
            : AppColors.lightSurfaceHigh,
        outline: isDark ? AppColors.darkOutline : AppColors.lightOutline,
        surfaceContainer: isDark
            ? AppColors.darkSurface
            : AppColors.lightSurface,
        surfaceContainerHigh: isDark
            ? AppColors.darkSurfaceHigh
            : AppColors.lightSurfaceHigh,
      );

  final baseText = isDark ? AppColors.darkText : AppColors.lightText;
  final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

  final inputDecoration = InputDecorationTheme(
    filled: true,
    fillColor: isDark
        ? AppColors.darkSurfaceHigh.withValues(alpha: 0.55)
        : AppColors.lightSurfaceHigh.withValues(alpha: 0.6),
    hintStyle: TextStyle(color: muted, fontSize: 15),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
            .withValues(alpha: 0.7),
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.violet, width: 1.6),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.danger),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: isDark
        ? AppColors.darkBackground
        : AppColors.lightBackground,
    textTheme: Typography.blackMountainView
        .apply(bodyColor: baseText, displayColor: baseText)
        .copyWith(
          bodyLarge: const TextStyle(fontSize: 15, height: 1.45),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.4),
          titleLarge: PsTextStyles.title,
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          labelLarge: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
    inputDecorationTheme: inputDecoration,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: baseText,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      iconTheme: IconThemeData(color: baseText),
    ),
    cardTheme: CardThemeData(
      color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(
      color: (isDark ? AppColors.darkOutline : AppColors.lightOutline)
          .withValues(alpha: 0.6),
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? AppColors.darkSurfaceHigh : Colors.white,
      contentTextStyle: TextStyle(color: baseText, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
