import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';

/// Rounded card with a subtle gradient (neon) border and optional soft glow —
/// used for selected tools, active states and hero surfaces.
class NeonBorderCard extends StatelessWidget {
  const NeonBorderCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.gradient = AppColors.gradientPrimary,
    this.glow = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final List<Color> gradient;
  final bool glow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(18);
    final base = theme.brightness == Brightness.dark
        ? AppColors.darkSurface
        : AppColors.lightSurface;

    final surface = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(colors: gradient),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.violet.withValues(alpha: 0.28),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.all(1.2),
      child: Container(
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(17.6),
        ),
        padding: padding,
        child: child,
      ),
    );

    if (onTap == null) return surface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: surface,
      ),
    );
  }
}
