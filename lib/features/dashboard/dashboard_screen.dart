import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../core/utils/time_format.dart';
import '../../shared/models/project.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/placeholder_thumbnail.dart';
import '../../shared/widgets/ps_status_badge.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/state_views.dart';

/// Home: recent projects + New Recap + quick actions.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final projects = ref.watch(projectsProvider);
    final user = ref.watch(authStateProvider).user;
    final name = (user?.displayName?.isNotEmpty ?? false)
        ? user!.displayName!
        : (user?.email.split('@').first ?? 'there');

    return RefreshIndicator(
      onRefresh: () async => ref.refresh(projectsProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          _WelcomeCard(name: name),
          const SizedBox(height: 16),
          // New Recap hero.
          GlowCard(
            glow: true,
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Create a recap',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Paste a video URL or upload a file, then generate a '
                        'script, subtitles and an export.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // ignore: use_build_context_synchronously
                _PlayButton(onTap: () => context.go(GoRoutes.recap)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(title: 'Quick tools', trailing: _DemoPill()),
          const SizedBox(height: 4),
          _QuickTools(),
          const SizedBox(height: 22),
          SectionHeader(
            title: 'Recent projects',
            trailing: TextButton(
              onPressed: () => context.go(GoRoutes.recap),
              child: const Text('New'),
            ),
          ),
          ..._recentProjects(projects),
        ],
      ),
    );
  }

  List<Widget> _recentProjects(AsyncValue<List<Project>> projects) {
    return projects.when(
      loading: () => const [SizedBox(height: 220, child: LoadingState())],
      error: (e, _) => [
        SizedBox(
          height: 240,
          child: ErrorState(message: e.toString(), onRetry: () {}),
        ),
      ],
      data: (list) {
        if (list.isEmpty) {
          return const [
            SizedBox(
              height: 260,
              child: EmptyState(
                icon: Icons.video_library_outlined,
                title: 'No projects yet',
                message:
                    'Create your first recap to see it here. Generated scripts, '
                    'edits and exports will appear as recent projects.',
                actionLabel: 'New recap',
              ),
            ),
          ];
        }
        return [
          for (final project in list) _ProjectCard(project: project),
          const SizedBox(height: 6),
        ];
      },
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.violet,
      shape: const CircleBorder(),
      elevation: 6,
      shadowColor: AppColors.violet.withValues(alpha: 0.5),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [AppColors.violet, AppColors.magenta],
            ),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
      ),
    );
  }
}

class _QuickTools extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const tools = [
      (Icons.auto_awesome_rounded, 'AI Recap', GoRoutes.recap),
      (Icons.movie_creation_outlined, 'Video Editor', GoRoutes.editor),
      (Icons.translate_rounded, 'Subtitle Translator', GoRoutes.subtitles),
      (Icons.auto_fix_high_rounded, 'Motion Effects', GoRoutes.movieEffects),
      (Icons.animation_outlined, 'Script Animation', GoRoutes.movieScript),
      (Icons.movie_filter_outlined, 'Video Renderer', GoRoutes.render),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.15,
      children: [
        for (final (icon, label, route) in tools)
          _QuickToolTile(icon: icon, label: label, route: route),
      ],
    );
  }
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({
    required this.icon,
    required this.label,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go(route),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: AppColors.electricBlue),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seed = project.id.hashCode.abs();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlowCard(
        padding: const EdgeInsets.all(12),
        onTap: () => context.go(GoRoutes.editor),
        child: Row(
          children: [
            PlaceholderThumbnail(width: 76, height: 56, seed: seed, label: ''),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      PsStatusBadge(status: project.status),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_sourceLabel(project)} • '
                          '${TimeFormat.relative(project.updatedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(Project p) => switch (p.sourceType) {
    'youtube' => 'YouTube',
    'tiktok' => 'TikTok',
    'video' => 'Video',
    'image' => 'Image',
    'transcript' => 'Transcript',
    _ => 'Local',
  };
}

class _DemoPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.amber.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Text(
      'DEMO',
      style: TextStyle(
        color: AppColors.amber,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    ),
  );
}

/// Gradient welcome banner (sample design: "Welcome back, {name} 👋").
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: AppColors.gradientPrimary),
        boxShadow: [
          BoxShadow(
            color: AppColors.violet.withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome back, $name 👋',
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Create amazing recap videos today!',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
