import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../core/utils/time_format.dart';
import '../../shared/models/movie_recap.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/placeholder_thumbnail.dart';
import '../../shared/widgets/ps_button.dart';
import '../../shared/widgets/state_views.dart';

/// Recap Dashboard (A): new projects, saved projects, processing history and
/// exported videos.
class MovieRecapHomeScreen extends ConsumerWidget {
  const MovieRecapHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);

    if (state.loading) {
      return const LoadingState(label: 'Loading movie recap…');
    }

    final exported = state.projects
        .where((p) => p.status == 'exported')
        .toList();
    final jobs = [for (final p in state.projects) ...p.jobs]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        GlowCard(
          glow: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Automatic Movie Recap',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Import a movie, let the engine detect scenes, write a recap '
                'script, build subtitles, apply motion effects and produce an '
                'export — reviewing and editing at every step.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.65),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PsButton.primary(
                      label: 'Import video / transcript',
                      icon: Icons.add_rounded,
                      onPressed: () async {
                        final ok = await controller.importVideo();
                        if (ok && context.mounted) {
                          context.go(GoRoutes.movieAnalysis);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (state.info != null) ...[
          const SizedBox(height: 10),
          _Paper(text: state.info!, ok: true),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 10),
          _Paper(text: state.error!, ok: false),
        ],
        const SizedBox(height: 22),
        _SectionTitle(
          'Recent projects',
          trailing: TextButton(
            onPressed: () => context.go(GoRoutes.movieImport),
            child: const Text('Import'),
          ),
        ),
        if (state.projects.isEmpty)
          const EmptyState(
            icon: Icons.movie_creation_outlined,
            title: 'No movie recap projects',
            message:
                'Import an MP4/MOV/mkv file or a transcript to start your first '
                'automatic recap.',
            actionLabel: 'Import video',
          )
        else
          for (final project in state.projects)
            _ProjectCard(
              project: project,
              onTap: () async {
                await controller.selectProject(project.id);
                if (context.mounted) context.go(GoRoutes.movieAnalysis);
              },
            ),
        const SizedBox(height: 22),
        const _SectionTitle('Processing history'),
        if (jobs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('No jobs yet. Run the automatic engine to start one.'),
          )
        else
          for (final job in jobs) _JobRow(job: job),
        const SizedBox(height: 22),
        const _SectionTitle('Exported videos'),
        if (exported.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Nothing exported yet. Finished recap exports will appear here '
              '(demo build writes an honest manifest, not a real video).',
            ),
          )
        else
          for (final project in exported) _ExportedRow(project: project),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap});
  final MovieRecapProject project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seed = project.id.hashCode.abs();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlowCard(
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Row(
          children: [
            PlaceholderThumbnail(width: 68, height: 50, seed: seed, label: ''),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${project.media?.probedOk == true ? '${project.media!.width}×${project.media!.height} • '
                              '${TimeFormat.clock(project.media!.durationMs)} • ' : ''}'
                    '${_statusLabel(project.status)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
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

  static String _statusLabel(String status) => switch (status) {
    'imported' => 'Imported',
    'analyzed' => 'Analyzed',
    'scripted' => 'Scripted',
    'rendered' => 'Rendered',
    'exported' => 'Exported',
    _ => 'Draft',
  };
}

class _JobRow extends StatelessWidget {
  const _JobRow({required this.job});
  final PersistedJob job;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, label) = switch (job.status) {
      'done' => (AppColors.aqua, 'Done'),
      'running' => (AppColors.electricBlue, 'Running'),
      'error' => (AppColors.danger, 'Error'),
      'cancelled' => (AppColors.darkTextMuted, 'Cancelled'),
      _ => (AppColors.amber, job.status),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: theme.colorScheme.surfaceContainerHighest,
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.name,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${job.stage} • ${TimeFormat.relative(job.createdAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportedRow extends StatelessWidget {
  const _ExportedRow({required this.project});
  final MovieRecapProject project;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.aqua,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              project.title,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            'Demo manifest',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper({required this.text, required this.ok});
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.aqua : AppColors.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
