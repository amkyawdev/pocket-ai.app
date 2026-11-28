import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../core/utils/time_format.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/placeholder_thumbnail.dart';
import '../../shared/widgets/ps_button.dart';
import '../../shared/widgets/state_views.dart';

class MovieVideoImportScreen extends ConsumerWidget {
  const MovieVideoImportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const DemoBanner(
          text:
              'Video Import: MP4/MOV/M4V/3GP metadata is probed on-device. '
              'MKV/WebM/AVI import but their metadata is not readable without '
              'a media backend (ffprobe) — shown honestly below. Thumbnails are '
              'generated placeholders until a real video engine is wired.',
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Import a local video',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Supports mp4, mov, m4v, 3gp, mkv, webm and avi. Metadata is '
                'probed automatically for ISO-BMFF containers.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              PsButton.primary(
                label: 'Pick video file',
                icon: Icons.video_file_outlined,
                onPressed: () async {
                  final ok = await controller.importVideo();
                  if (ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(state.info ?? 'Imported.')),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              PsButton.secondary(
                label: 'Import transcript (SRT/TXT)',
                icon: Icons.notes_rounded,
                onPressed: () async {
                  final ok = await controller.importVideo();
                  if (ok && context.mounted) {
                    context.go(GoRoutes.movieScript);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Current project',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (project == null)
          const EmptyState(
            icon: Icons.video_library_outlined,
            title: 'No project imported',
            message:
                'Pick a video or transcript to populate metadata and metadata '
                'status here.',
          )
        else
          GlowCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PlaceholderThumbnail(
                      width: 76,
                      height: 60,
                      seed: project.id.hashCode.abs(),
                      label: '',
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        project.title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _MetaRow(
                  label: 'Container',
                  value: project.media?.container ?? '—',
                ),
                _MetaRow(
                  label: 'Duration',
                  value:
                      project.media?.durationMs != null &&
                          project.media!.durationMs > 0
                      ? TimeFormat.clock(project.media!.durationMs)
                      : 'unavailable',
                ),
                _MetaRow(
                  label: 'Resolution',
                  value: project.media?.probedOk == true
                      ? '${project.media!.width}×${project.media!.height}'
                      : 'unavailable',
                ),
                _MetaRow(
                  label: 'Codec',
                  value: project.media?.codec?.isEmpty == false
                      ? project.media!.codec!
                      : 'unavailable',
                ),
                if (project.media?.probeNote != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    project.media!.probeNote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.amber,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(
          'Metadata is read from the file\'s own header (mvhd/tkhd/stsd). No '
          'metadata ever leaves the device.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                color: value == 'unavailable'
                    ? AppColors.amber
                    : AppColors.electricBlueBright,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
