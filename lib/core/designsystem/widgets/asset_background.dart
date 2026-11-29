import 'package:flutter/material.dart';

/// Full-bleed background image with a readability scrim.
///
/// Uses `BoxFit.cover` so the art never stretches (it crops on wider/taller
/// screens). A theme-aware scrim keeps UI text and controls readable on top of
/// the decorative art. In light mode the scrim lightens the image so it stays a
/// subtle wash behind the light theme.
class AssetBackground extends StatelessWidget {
  const AssetBackground({
    super.key,
    required this.asset,
    this.scrimOpacity,
    this.child,
  });

  final String asset;

  /// 0..1. Defaults to 0.34 in dark mode and 0.72 in light mode.
  final double? scrimOpacity;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final opacity = scrimOpacity ?? (isDark ? 0.34 : 0.72);
    final scrimColor = isDark ? Colors.black : Colors.white;

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          asset,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
        ColoredBox(color: scrimColor.withValues(alpha: opacity)),
        if (child != null) child!,
      ],
    );
  }
}