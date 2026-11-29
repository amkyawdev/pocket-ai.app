import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';
import 'package:pocket_studio/feature/editor/recap/movie_recap_controller.dart';

/// Recap Dashboard (Design.md §5): New Recap Project CTA, recent recaps with
/// tabbed views (Recent / Saved / Processing / Exported), empty/loading/error.
class MovieRecapHomeScreen extends ConsumerStatefulWidget {
  const MovieRecapHomeScreen({super.key});

  @override
  ConsumerState<MovieRecapHomeScreen> createState() =>
      _MovieRecapHomeScreenState();
}

class _MovieRecapHomeScreenState extends ConsumerState<MovieRecapHomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final theme = Theme.of(context);

    final all = state.projects;
    final saved = all
        .where(
          (p) =>
              ['draft', 'imported', 'analyzed', 'scripted'].contains(p.status),
        )
        .toList();
    final processing = all
        .where(
          (p) =>
              ['generating', 'rendering'].contains(p.status) ||
              p.jobs.any((j) => j.status == 'running' || j.status == 'queued'),
        )
        .toList();
    final exported = all.where((p) => p.status == 'exported').toList();
    final lists = [all, saved, processing, exported];
    final shown = lists[_tab.clamp(0, lists.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Automatic Movie Recap',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Import, analyze, script, subtitle, effects and export.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PsButton.primary(
                label: 'New Recap',
                icon: Icons.add_rounded,
                expand: false,
                onPressed: () async {
                  final ok = await controller.importVideo();
                  if (ok && context.mounted) context.go(GoRoutes.movieAnalysis);
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.go(GoRoutes.movieImport),
                  icon: const Icon(Icons.video_file_outlined, size: 18),
                  label: const Text('Import video'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.go(GoRoutes.movieAutoEngine),
                  icon: const Icon(
                    Icons.precision_manufacturing_outlined,
                    size: 18,
                  ),
                  label: const Text('Auto engine'),
                ),
              ),
            ],
          ),
        ),
        if (state.info != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _Notice(text: state.info!, ok: true),
          ),
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _Notice(text: state.error!, ok: false),
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Recent')),
              ButtonSegment(value: 1, label: Text('Saved')),
              ButtonSegment(value: 2, label: Text('Processing')),
              ButtonSegment(value: 3, label: Text('Exported')),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Builder(
            builder: (context) {
              if (state.loading)
                return const LoadingState(label: 'Loading recaps…');
              if (shown.isEmpty) {
                return EmptyState(
                  icon: Icons.movie_creation_outlined,
                  title: _emptyTitle(),
                  message: _emptyMessage(),
                  actionLabel: 'New recap project',
                  onAction: () async {
                    final ok = await controller.importVideo();
                    if (ok && context.mounted)
                      context.go(GoRoutes.movieAnalysis);
                  },
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  for (final p in shown)
                    PsProjectCard(
                      title: p.title,
                      subtitle: _subtitle(p),
                      status: p.status,
                      seed: p.id.hashCode.abs(),
                      onTap: () async {
                        await controller.selectProject(p.id);
                        if (context.mounted) context.go(GoRoutes.movieAnalysis);
                      },
                      onOverflow: () => _overflow(context, controller, p),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  String _emptyTitle() => switch (_tab) {
    1 => 'No saved projects',
    2 => 'Nothing processing',
    3 => 'No exports yet',
    _ => 'No movie recap projects',
  };

  String _emptyMessage() => switch (_tab) {
    2 => 'Run the automatic engine to see processing jobs here.',
    3 => 'Finished exports will appear here (demo build writes a manifest).',
    _ =>
      'Import an MP4/MOV/mkv file or a transcript to start your first recap.',
  };

  String _subtitle(MovieRecapProject p) {
    final media = p.media;
    final dur = media?.probedOk == true
        ? TimeFormat.clock(media!.durationMs)
        : 'metadata n/a';
    final updated = p.updatedAt == null
        ? ''
        : ' • ${TimeFormat.relative(p.updatedAt!)}';
    return '$dur$updated';
  }

  Future<void> _overflow(
    BuildContext context,
    MovieRecapController controller,
    MovieRecapProject p,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: const Text('Open'),
              onTap: () {
                Navigator.pop(context);
                controller.selectProject(p.id);
                context.go(GoRoutes.movieAnalysis);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              title: const Text(
                'Delete',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: () {
                Navigator.pop(context);
                controller.deleteProject(p.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.ok});
  final String text;
  final bool ok;
  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.aqua : AppColors.danger;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.12),
      ),
      child: Row(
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
