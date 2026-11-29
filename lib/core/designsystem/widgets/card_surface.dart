import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A card whose background is the shared `card-background.svg` artwork, so all
/// dashboard tiles share one consistent glass look.
class CardSurface extends StatelessWidget {
  const CardSurface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
    this.radius = 20,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        children: [
          Positioned.fill(
            child: SvgPicture.asset(
              'assets/svg/card-background.svg',
              fit: BoxFit.fill,
              alignment: Alignment.center,
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}