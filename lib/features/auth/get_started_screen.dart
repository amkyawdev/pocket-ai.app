import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/theme.dart';
import '../../shared/widgets/ps_brand.dart';
import '../../shared/widgets/ps_button.dart';
import 'auth_background.dart';

/// Landing screen: brand hero + Get Started / Log in.
class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                const Align(alignment: Alignment.centerLeft, child: PsBrand()),
                const SizedBox(height: 12),
                const Spacer(),
                const Center(child: PhoneMockup()),
                const SizedBox(height: 28),
                Text(
                  'Turn any footage into a\ncinematic recap.',
                  textAlign: TextAlign.center,
                  style: PsTextStyles.headline,
                ),
                const SizedBox(height: 10),
                Text(
                  'Generate recap scripts, edit in a multi-track studio, '
                  'sync subtitles and render vertical, square or landscape exports.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.brightness == Brightness.dark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                PsButton.primary(
                  label: 'Get Started',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => context.go('/auth/register'),
                ),
                const SizedBox(height: 12),
                PsButton.secondary(
                  label: 'I already have an account',
                  onPressed: () => context.go('/auth/login'),
                ),
                const SizedBox(height: 16),
                Text(
                  'Email registration • verification • forgot-password',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
