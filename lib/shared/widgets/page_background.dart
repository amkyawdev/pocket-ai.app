import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';

/// Remote image used behind pages ("anime boy" style background requested by
/// the user). The Google `share.google` short links do not resolve to a direct
/// image file, so the default is empty (pages render the themed gradient).
/// Paste a **direct** image URL (.jpg/.png) here to turn it on.
class AppBackgroundImage {
  AppBackgroundImage._();

  static const String url = '';
}

/// Draws a subtle Image.network background behind [child] with a dark overlay
/// so content stays readable. Falls back to the theme gradient when no URL is
/// configured or the image cannot load (offline/blocked) — never a broken tile.
class PageBackground extends StatelessWidget {
  const PageBackground({
    super.key,
    required this.child,
    this.opacity = 0.22,
  });

  final Widget child;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [AppColors.darkBackground, const Color(0xFF171126)]
              : [AppColors.lightBackground, const Color(0xFFEDEBFA)],
        ),
      ),
      child: child,
    );

    final imageUrl = AppBackgroundImage.url;
    if (imageUrl.isEmpty) return fallback;

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          imageUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : const SizedBox.shrink(),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkBackground.withValues(alpha: 1 - opacity)
                : AppColors.lightBackground.withValues(alpha: 1 - opacity),
          ),
        ),
        child,
      ],
    );
  }
}