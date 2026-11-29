import 'package:flutter/material.dart';

/// Pocket Studio brand palette — matches Design.md.
///
/// Deep near-black/navy base with violet, electric blue, magenta and pink
/// accents. Light theme is a clean studio look with the same accents.
class AppColors {
  AppColors._();

  // ---- Dark palette (Design.md — source of truth) -------------------------
  static const Color darkBackground = Color(0xFF080610); // primary bg
  static const Color darkBackgroundAlt = Color(0xFF100B1D); // secondary
  static const Color darkSurface = Color(0xFF171126); // surface
  static const Color darkSurfaceHigh = Color(0xFF211832); // elevated
  static const Color darkOutline = Color(0xFF49305F); // subtle border
  static const Color darkActiveBorder = Color(0xFFA855F7); // active border
  static const Color darkText = Color(0xFFFFFFFF);
  static const Color darkTextMuted = Color(0xFFB8AEC9);
  static const Color darkTextFaint = Color(0xFF777087);

  // ---- Light palette ------------------------------------------------------
  static const Color lightBackground = Color(0xFFF7F7FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEEEEF6);
  static const Color lightOutline = Color(0xFFE2E2EE);
  static const Color lightText = Color(0xFF171724);
  static const Color lightTextMuted = Color(0xFF5C5C6E);

  // ---- Gradient accents (Design.md) ----------------------------------------
  static const Color violet = Color(0xFF7C3AED);
  static const Color violetBright = Color(0xFFA78BFA);
  static const Color purple = Color(0xFF9333EA);
  static const Color electricBlue = Color(0xFF3B82F6);
  static const Color electricBlueBright = Color(0xFF93C5FD);
  static const Color magenta = Color(0xFFE11D9A);
  static const Color pink = Color(0xFFF43F9E);
  static const Color aqua = Color(0xFF22E0C8);
  static const Color amber = Color(0xFFFFB74D);
  static const Color danger = Color(0xFFFF5A6E);

  static const List<Color> gradientBrand = [
    violet,
    electricBlue,
    magenta,
    pink,
  ];

  /// Primary gradient for CTAs and active states.
  static const List<Color> gradientPrimary = [
    Color(0xFFF400A7),
    Color(0xFF8F10F5),
    Color(0xFF3C73FF),
  ];

  static const List<Color> gradientAuth = [
    Color(0xFF7C3AED),
    Color(0xFF3B82F6),
    Color(0xFFE11D9A),
  ];
}
