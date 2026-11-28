import 'package:flutter/material.dart';

/// Pocket Studio brand palette.
///
/// Dark: deep violet-navy surfaces with electric blue, violet, magenta and pink
/// accents — a premium cinematic video-editing identity. Light: a clean, soft
/// studio look that keeps the same accents legible on light surfaces.
class AppColors {
  AppColors._();

  // ---- Dark palette -------------------------------------------------------
  static const Color darkBackground = Color(0xFF0B0B14);
  static const Color darkSurface = Color(0xFF15151F);
  static const Color darkSurfaceHigh = Color(0xFF1E1E2C);
  static const Color darkOutline = Color(0xFF2A2A3C);
  static const Color darkText = Color(0xFFF4F4FA);
  static const Color darkTextMuted = Color(0xFF9C9CAC);

  // ---- Light palette ------------------------------------------------------
  static const Color lightBackground = Color(0xFFF7F7FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEEEEF6);
  static const Color lightOutline = Color(0xFFE2E2EE);
  static const Color lightText = Color(0xFF171724);
  static const Color lightTextMuted = Color(0xFF5C5C6E);

  // ---- Shared accents -----------------------------------------------------
  static const Color electricBlue = Color(0xFF3D8BFF);
  static const Color electricBlueBright = Color(0xFF6FB0FF);
  static const Color violet = Color(0xFF7C4DFF);
  static const Color violetBright = Color(0xFFB199FF);
  static const Color magenta = Color(0xFFD62070);
  static const Color pink = Color(0xFFFF4D9D);
  static const Color aqua = Color(0xFF22E0C8);
  static const Color amber = Color(0xFFFFB74D);
  static const Color danger = Color(0xFFFF5A6E);

  static const List<Color> gradientBrand = [
    violet,
    electricBlue,
    magenta,
    pink,
  ];

  /// A compact gradient used for auth hero art and brand glow.
  static const List<Color> gradientAuth = [
    Color(0xFF7C4DFF),
    Color(0xFF3D8BFF),
    Color(0xFFD62070),
  ];
}
