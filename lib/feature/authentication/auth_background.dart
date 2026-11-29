import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/widgets/page_background.dart';

/// Auth hero background: an original cinematic "stealth" backdrop — top
/// spotlight, diagonal light streaks and a vignette over the dark base, plus
/// soft violet/blue glows. Drawn entirely in Flutter (no bundled artwork).
class AuthBackground extends StatelessWidget {
  const AuthBackground({
    super.key,
    required this.child,
    this.background = 'assets/background/auth-bg.png',
  });

  final Widget child;

  /// Background art path. Get Started passes `started-bg.png`; the auth
  /// screens use the default `auth-bg.png`.
  final String background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return PageBackground(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Image.asset(
                background,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
          // Readability scrim: darkens in dark mode, lightens in light mode.
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: (isDark ? Colors.black : Colors.white).withValues(
                  alpha: isDark ? 0.30 : 0.55,
                ),
              ),
            ),
          ),
          if (isDark)
            Positioned(
              top: -120,
              right: -100,
              child: _Glow(
                color: AppColors.violet.withValues(alpha: 0.22),
                size: 320,
              ),
            ),
          if (isDark)
            Positioned(
              bottom: -140,
              left: -110,
              child: _Glow(
                color: AppColors.electricBlue.withValues(alpha: 0.18),
                size: 340,
              ),
            ),
          if (isDark)
            Positioned(
              top: 70,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    'POCKET STUDIO',
                    style: TextStyle(
                      fontSize: 40,
                      height: 0.95,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
              ),
            ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

/// Decorative "phone" hero used on the Get Started screen.
class PhoneMockup extends StatelessWidget {
  const PhoneMockup({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 170,
          height: 320,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0.03),
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _PhoneLine(width: 40, color: AppColors.pink),
                const Spacer(),
                _PhoneThumb(seed: 0, icon: Icons.auto_awesome_rounded),
                const SizedBox(height: 10),
                _PhoneThumb(seed: 1, icon: Icons.movie_creation_outlined),
                const SizedBox(height: 10),
                _PhoneThumb(seed: 2, icon: Icons.closed_caption_outlined),
                const Spacer(),
                _PhoneLine(width: 60, color: AppColors.electricBlue),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PhoneLine extends StatelessWidget {
  const _PhoneLine({required this.width, required this.color});
  final double width;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    height: 5,
    width: width,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

class _PhoneThumb extends StatelessWidget {
  const _PhoneThumb({required this.seed, required this.icon});
  final int seed;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    height: 52,
    width: double.infinity,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      gradient: LinearGradient(
        colors: seed == 0
            ? const [AppColors.violet, AppColors.electricBlue]
            : seed == 1
            ? const [AppColors.magenta, AppColors.pink]
            : const [AppColors.aqua, AppColors.violet],
      ),
    ),
    child: Icon(icon, color: Colors.white, size: 20),
  );
}
