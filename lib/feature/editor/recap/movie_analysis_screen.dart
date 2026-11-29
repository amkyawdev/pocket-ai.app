import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/domain/project/scene_baseline.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/core/designsystem/widgets/demo_banner.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';

class MovieAnalysisScreen extends ConsumerWidget {
  const MovieAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    if (project == null) {
      return EmptyState(
        icon: Icons.preview_outlined,
        title: 'Open a project to analyze',
        message: 'Import a video first, then run scene detection here.',
        actionLabel: 'Go to import',
        onAction: () => context.go(GoRoutes.movieImport),
      );
    }

    final media = project.media;
    final analysis = project.analysis;
    final probed = media != null && media.probedOk ? media : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _StepsStrip(current: 'Analyze'),
        const SizedBox(height: 14),
        const DemoBanner(
          text:
              'Scene detection runs a deterministic pacing baseline. True '
              'shot/scene classification and character/object recognition '
              'require a vision model or a media backend — reported as '
              'unavailable when not configured (never faked).',
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                project.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                probed == null
                    ? (media?.probeNote ?? 'No media metadata.')
                    : '${probed.width}×${probed.height} • '
                          '${TimeFormat.clock(probed.durationMs)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              PsButton.primary(
                label: analysis == null
                    ? 'Run scene detection (baseline)'
                    : 'Re-run scene detection',
                icon: Icons.auto_awesome_rounded,
                onPressed: probed == null
                    ? null
                    : () {
                        controller.updateAnalysis(
                          SceneBaseline.segment(probed.durationMs),
                        );
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Scene timeline',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        if (analysis == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'No analysis yet. Run scene detection to populate the timeline.',
            ),
          )
        else ...[
          Text(
            '${analysis.segments.length} scenes • '
            '${TimeFormat.clock(analysis.sourceDurationMs)} • '
            '${analysis.method}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < analysis.segments.length; i++)
            _SceneTile(
              segment: analysis.segments[i],
              onToggle: (selected) {
                final next = [
                  for (var j = 0; j < analysis.segments.length; j++)
                    j == i
                        ? analysis.segments[j].copyWith(selected: selected)
                        : analysis.segments[j],
                ];
                controller.updateAnalysis(analysis.copyWith(segments: next));
              },
              onEditTitle: (title) {
                final next = [
                  for (var j = 0; j < analysis.segments.length; j++)
                    j == i
                        ? analysis.segments[j].copyWith(title: title)
                        : analysis.segments[j],
                ];
                controller.updateAnalysis(analysis.copyWith(segments: next));
              },
            ),
          const SizedBox(height: 10),
          Text(
            '${analysis.selectedCount} selected • '
            '${TimeFormat.clock(analysis.totalSelectedMs)} used in the recap',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.electricBlueBright,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}

class _SceneTile extends StatelessWidget {
  const _SceneTile({
    required this.segment,
    required this.onToggle,
    required this.onEditTitle,
  });

  final SceneSegment segment;
  final ValueChanged<bool> onToggle;
  final ValueChanged<String> onEditTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kindColor = switch (segment.kind) {
      'dialogue' => AppColors.violetBright,
      _ => AppColors.electricBlueBright,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlowCard(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Checkbox(
              value: segment.selected,
              onChanged: (v) => onToggle(v ?? false),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    segment.title.isEmpty ? 'Scene' : segment.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${TimeFormat.timecode(segment.startMs)} → '
                    '${TimeFormat.timecode(segment.endMs)} • '
                    '${TimeFormat.clock(segment.durationMs)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: kindColor,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 17),
              onPressed: () => _editTitle(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editTitle(BuildContext context) async {
    final controller = TextEditingController(text: segment.title);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Scene title'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (value != null) onEditTitle(value);
    controller.dispose();
  }
}

class _StepsStrip extends StatelessWidget {
  const _StepsStrip({required this.current});
  final String current;

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Import',
      'Analyze',
      'Script',
      'Subtitles',
      'Effects',
      'Export',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final step in steps) ...[
            _StepChip(label: step, active: step == current),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({required this.label, required this.active});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: active
            ? AppColors.electricBlue.withValues(alpha: 0.18)
            : theme.colorScheme.surfaceContainerHighest,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: active
              ? AppColors.electricBlue
              : theme.colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
