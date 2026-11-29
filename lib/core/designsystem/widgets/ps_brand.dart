import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';

/// Pocket Studio brand mark. Uses the exact same image as the launcher icon so
/// the in-app logo and the app icon are one and the same artwork.
class PsBrandMark extends StatelessWidget {
  const PsBrandMark({super.key, this.size = 34, this.borderRadius = 10});

  final double size;
  final double borderRadius;

  static const assetPath = 'assets/icon/app_icon.png';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.violet.withValues(alpha: 0.45),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(assetPath, width: size, height: size, fit: BoxFit.cover),
    );
  }
}

/// Large, gradient-filled product title used on the auth screens.
class PsBrandTitle extends StatelessWidget {
  const PsBrandTitle({super.key, this.text = 'Recap Studio', this.fontSize = 36});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: AppColors.gradientPrimary,
      ).createShader(rect),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
          height: 1.05,
          color: Colors.white,
        ),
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
