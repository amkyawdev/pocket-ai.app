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
import '../../shared/widgets/ps_button.dart';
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
          PsButton.primary(
            label: 'New Recap Project',
            icon: Icons.add_rounded,
            onPressed: () => context.go(GoRoutes.movieRecap),
          ),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'Recent projects',
            trailing: TextButton(
              onPressed: () => context.go(GoRoutes.recap),
              child: const Text('New'),
            ),
          ),
          ..._recentProjects(context, ref, projects),
          const SizedBox(height: 22),
          SectionHeader(title: 'Quick access'),
          const SizedBox(height: 8),
          _QuickTools(),
        ],
      ),
    );
  }

  List<Widget> _recentProjects(BuildContext context, WidgetRef ref, AsyncValue<List<Project>> projects) {
    return projects.when(
      loading: () => const [SizedBox(height: 220, child: LoadingState())],
      error: (e, _) => [
        SizedBox(
          height: 240,
          child: ErrorState(message: e.toString(), onRetry: () => ref.invalidate(projectsProvider)),
        ),
      ],
      data: (list) {
        if (list.isEmpty) {
          return [
            SizedBox(
              height: 260,
              child: EmptyState(
                icon: Icons.video_library_outlined,
                onAction: () => context.go(GoRoutes.recap),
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
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [
              for (final project in list) _ProjectGridTile(project: project),
            ],
          ),
          const SizedBox(height: 6),
        ];
      },
    );
  }
}

class _QuickTools extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const tools = [
      (Icons.auto_awesome_rounded, 'AI Recap', GoRoutes.recap),
      (Icons.movie_creation_outlined, 'Video Editor', GoRoutes.editor),
      (Icons.closed_caption_outlined, 'Subtitles in Editor', GoRoutes.editor),
      (Icons.auto_fix_high_rounded, 'Motion Effects', GoRoutes.movieEffects),
      (Icons.description_outlined, 'Recap Script', GoRoutes.movieScript),
      (Icons.movie_filter_outlined, 'Video Renderer', GoRoutes.render),
    ];
    return GridView.count(
      crossAxisCount: MediaQuery.sizeOf(context).width < 350 ? 2 : 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.4,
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
      color: theme.brightness == Brightness.dark
          ? AppColors.darkSurface
          : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go(route),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.violet.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 22, color: AppColors.violetBright),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                maxLines: 2,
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

class _ProjectGridTile extends StatelessWidget {
  const _ProjectGridTile({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.go(GoRoutes.editor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: PlaceholderThumbnail(
              seed: project.id.hashCode.abs(),
              label: '',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            project.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              PsStatusBadge(status: project.status),
              const Spacer(),
              Text(
                TimeFormat.relative(project.updatedAt),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 10,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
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
        gradient: const LinearGradient(colors: [Color(0xFF531399), Color(0xFF1A0935), Color(0xFF0D0920)]),
        border: Border.all(color: AppColors.violet.withValues(alpha: 0.7)),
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
