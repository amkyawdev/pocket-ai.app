import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../services/movie_recap/job_service.dart';
import '../../shared/widgets/compact_action_button.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/ps_button.dart';
import '../../shared/widgets/state_views.dart';

/// Automatic Editing Engine (H): runs the deterministic pipeline
/// (probe → analyze → script → subtitles → effects → export) with progress,
/// cancel, retry and persisted per-project jobs.
class AutoEditEngineScreen extends ConsumerWidget {
  const AutoEditEngineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final job = state.job;
    final theme = Theme.of(context);

    if (project == null) {
      return EmptyState(
        icon: Icons.precision_manufacturing_outlined,
        title: 'No project selected',
        message: 'Open a movie recap project to run the automatic engine.',
        actionLabel: 'Go to import',
        onAction: () => context.go(GoRoutes.movieImport),
      );
    }

    final running =
        job?.status == JobStatus.running || job?.status == JobStatus.queued;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          project.title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Run the recap pipeline: probe → detect scenes → write narration → '
          'build subtitles → apply effects → export.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        const DemoBanner(
          text:
              'The automatic pipeline runs real local steps (media probe, '
              'baseline scene detection) and builds an export manifest. Real '
              'AI classification/TTS/encoding are reported as unavailable '
              'instead of faked.',
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PsButton.primary(
                      label: running ? 'Running…' : 'Start automatic recap',
                      icon: Icons.play_arrow_rounded,
                      loading: running,
                      onPressed: running
                          ? null
                          : () => controller.runPipeline(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PsButton.secondary(
                      label: 'Demo run',
                      icon: Icons.science_outlined,
                      onPressed: running
                          ? null
                          : () => controller.runPipeline(demo: true),
                    ),
                  ),
                ],
              ),
              if (running) ...[
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: (job?.progress ?? 0).clamp(0, 1),
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
              if (job != null) ...[
                const SizedBox(height: 12),
                _JobStatusLine(job: job),
              ],
              const SizedBox(height: 10),
              if (running)
                CompactActionButton(
                  icon: Icons.stop_rounded,
                  label: 'Cancel',
                  danger: true,
                  onPressed: controller.cancelPipeline,
                )
              else if (job?.status == JobStatus.error ||
                  job?.status == JobStatus.cancelled)
                CompactActionButton(
                  icon: Icons.refresh_rounded,
                  label: 'Retry',
                  active: true,
                  onPressed: controller.retryPipeline,
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Pipeline stages',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        for (final stage in const [
          'Probe media',
          'Detect scenes',
          'Write recap script',
          'Build subtitles',
          'Apply effects',
          'Render export',
        ])
          _StageRow(
            label: stage,
            current:
                job?.status == JobStatus.running &&
                (job?.stage == stage ||
                    (job?.stage ?? '').isEmpty ||
                    job?.stage == 'preparing'),
            done: job?.status == JobStatus.done,
          ),
        const SizedBox(height: 18),
        GlowCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Manual review before export',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Every stage can be reviewed and edited: scene selection and '
                'titles (Analysis), narration (Script), styles (Subtitles) and '
                'effects (Motion Effects). The pipeline never replaces your '
                'edits.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.label,
    required this.current,
    required this.done,
  });
  final String label;
  final bool current;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = done
        ? AppColors.aqua
        : current
        ? AppColors.electricBlue
        : theme.colorScheme.onSurface.withValues(alpha: 0.35);
    final icon = done
        ? Icons.check_circle_outline_rounded
        : current
        ? Icons.hourglass_top_rounded
        : Icons.circle_outlined;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 10),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: done || current ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _JobStatusLine extends StatelessWidget {
  const _JobStatusLine({required this.job});
  final JobState job;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = job.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${job.stage} • ${(job.progress * 100).round()}%',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(
            error,
            style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
          ),
        ],
      ],
    );
  }
}
