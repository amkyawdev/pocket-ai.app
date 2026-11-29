import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/widgets/app_version_label.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_brand.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        GlowCard(
          glow: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const PsBrand(markSize: 44),
              const SizedBox(height: 12),
              const AppVersionLabel(
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'A premium AI video recap editing studio: generate recap '
                'scripts, edit in a multi-track studio, manage subtitles and '
                'render exports.\n\n'
                'Dark cinematic theme with violet, electric blue, magenta and '
                'pink accents — plus a full light theme.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Row(
          icon: Icons.architecture_outlined,
          title: 'Architecture',
          detail:
              'Feature-first Flutter app with Riverpod state, go_router '
              'navigation, provider-specific AI adapters, and a renderer '
              'isolated behind RenderService.',
        ),
        const SizedBox(height: 10),
        _Row(
          icon: Icons.lock_outline_rounded,
          title: 'Security',
          detail:
              'API keys and accounts live in the device secure vault '
              '(Keystore/Keychain). Keys are never logged or committed.',
        ),
        const SizedBox(height: 10),
        _Row(
          icon: Icons.science_outlined,
          title: 'Real media pipeline',
          detail:
              'Live preview uses the real video player; export runs the real '
              'FFmpeg encoder. AI features use your configured provider keys.',
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => context.go(GoRoutes.docs),
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: const Text('Read the docs'),
        ),
        const SizedBox(height: 8),
        Text(
          'Original concept and design. Not affiliated with any video editor '
          'brand. Placeholder artwork is original.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.detail});
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.electricBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
