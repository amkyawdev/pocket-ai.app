import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';

/// Rounded card with a restrained gradient border/glow, used for surfaces that
/// should feel "studio" without being noisy.
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.glow = false,
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool glow;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base =
        color ??
        (theme.brightness == Brightness.dark
            ? AppColors.darkSurface
            : AppColors.lightSurface);
    final borderRadius = BorderRadius.circular(18);

    final surface = Container(
      decoration: BoxDecoration(
        color: base,
        borderRadius: borderRadius,
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? AppColors.violet.withValues(alpha: glow ? 0.65 : 0.24)
              : theme.dividerColor.withValues(alpha: 0.5),
        ),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.violet.withValues(alpha: 0.22),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return surface;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: borderRadius, child: surface),
    );
  }
}
