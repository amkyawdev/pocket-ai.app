import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_brand.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/feature/authentication/auth_background.dart';

/// Pocket Studio welcome page.
class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthBackground(
      background: 'assets/background/started-bg.png',
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 420,
                    minHeight: (constraints.maxHeight - 56).clamp(0.0, double.infinity),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 220,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.magenta.withValues(alpha: 0.22),
                              AppColors.violet.withValues(alpha: 0.28),
                              AppColors.electricBlue.withValues(alpha: 0.12),
                            ],
                          ),
                          border: Border.all(color: AppColors.violet.withValues(alpha: 0.45)),
                        ),
                        child: const Center(child: PsBrandMark(size: 76, borderRadius: 22)),
                      ),
                      const SizedBox(height: 30),
                      Text(
                        'Pocket Studio',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w900, letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'AI recap · Video editor · Subtitles',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Turn your footage into a story.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.violetBright, fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 28),
                      PsButton.primary(
                        label: 'Get started',
                        icon: Icons.arrow_forward_rounded,
                        onPressed: () => context.go('/auth/register'),
                      ),
                      const SizedBox(height: 12),
                      PsButton.secondary(
                        label: 'Log in',
                        onPressed: () => context.go('/auth/login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
