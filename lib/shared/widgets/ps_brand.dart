import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';
import 'svg_icon.dart';

/// Pocket Studio brand mark — an original gradient play/spark mark.
class PsBrandMark extends StatelessWidget {
  const PsBrandMark({super.key, this.size = 34, this.borderRadius = 10});

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.gradientBrand,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.violet.withValues(alpha: 0.45),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SvgIcon(
        'assets/svg/brand_mark.svg',
        size: size,
        fallback: Icons.bolt_rounded,
        color: Colors.white,
      ),
    );
  }
}

/// Full brand lockup used in app bars and the auth screen.
class PsBrand extends StatelessWidget {
  const PsBrand({super.key, this.markSize = 30, this.subtle = false});

  final double markSize;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PsBrandMark(size: markSize),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Pocket Studio',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            if (!subtle)
              Text(
                'AI recap studio',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  fontSize: 11,
                  letterSpacing: 0.2,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
