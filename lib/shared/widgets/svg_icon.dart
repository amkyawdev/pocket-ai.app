import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Loads a bundled SVG asset with an [Icon] fallback, so a missing asset never
/// breaks the layout. Sizes follow [size].
class SvgIcon extends StatelessWidget {
  const SvgIcon(
    this.assetPath, {
    super.key,
    this.size = 24,
    this.color,
    this.fallback = Icons.circle_outlined,
  });

  final String assetPath;
  final double size;
  final Color? color;
  final IconData fallback;

  @override
  Widget build(BuildContext context) {
    try {
      return SvgPicture.asset(
        assetPath,
        width: size,
        height: size,
        colorFilter: color == null
            ? null
            : ColorFilter.mode(color!, BlendMode.srcIn),
      );
    } catch (_) {
      return Icon(fallback, size: size, color: color);
    }
  }
}
