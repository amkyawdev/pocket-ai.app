import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';

/// Original placeholder thumbnail for clips and project cards — a generated
/// gradient tile with theme colors, not copied artwork.
class PlaceholderThumbnail extends StatelessWidget {
  const PlaceholderThumbnail({
    super.key,
    this.label = '',
    this.seed = 0,
    this.icon = Icons.movie_creation_outlined,
    this.height,
    this.width,
    this.rounded = 12,
  });

  final String label;
  final int seed;
  final IconData icon;
  final double? height;
  final double? width;
  final double rounded;

  static const _palette = [
    [AppColors.electricBlue, AppColors.violet],
    [AppColors.violet, AppColors.magenta],
    [AppColors.magenta, AppColors.pink],
    [AppColors.aqua, AppColors.electricBlue],
    [AppColors.pink, AppColors.violet],
  ];

  @override
  Widget build(BuildContext context) {
    final colors =
        _palette[(seed % _palette.length + _palette.length) % _palette.length];
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(rounded),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -14,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          Center(child: Icon(icon, color: Colors.white, size: 26)),
          if (label.isNotEmpty)
            Positioned(
              left: 8,
              bottom: 7,
              right: 8,
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
