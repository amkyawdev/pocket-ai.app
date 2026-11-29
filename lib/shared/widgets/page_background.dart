import 'package:flutter/material.dart';

/// App-wide page background: a subtle theme-gradient (Design.md) behind
/// [child]. Uses the active [ThemeData] color scheme so light/dark/system all
/// work; no remote image. Keeps content readable with low-contrast gradients.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [scheme.surface, scheme.surfaceContainerLowest]
              : [scheme.surface, scheme.surfaceContainerHighest],
        ),
      ),
      child: child,
    );
  }
}
