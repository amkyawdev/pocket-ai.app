import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/design/ps_design.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/placeholder_thumbnail.dart';
import '../../shared/widgets/ps_button.dart';

/// Recap Import (sample design): upload dropzone, YouTube/TikTok links,
/// Choose File, sample videos. URL retrieval is not bundled — surfaced honestly.
class MovieVideoImportScreen extends ConsumerWidget {
  const MovieVideoImportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    Future<void> pick() async {
      final ok = await controller.importVideo();
      if (ok && context.mounted) context.go(GoRoutes.movieAnalysis);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Text(
          'Recap Import',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bring in footage or a transcript to start a recap.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 14),
        // Dropzone
        InkWell(
          onTap: pick,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: AppColors.violet.withValues(alpha: 0.08),
              border: Border.all(
                color: AppColors.darkActiveBorder.withValues(alpha: 0.6),
                width: 1.4,
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: AppColors.gradientPrimary),
                  ),
                  child: const Icon(
                    Icons.cloud_upload_outlined,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Upload Video or Paste Link',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'MP4, MOV, MKV supported',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _LinkButton(
                icon: Icons.play_circle_outline_rounded,
                color: const Color(0xFFFF0033),
                label: 'YouTube URL',
                onTap: () => _showUrlInfo(context, 'YouTube'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _LinkButton(
                icon: Icons.music_note_outlined,
                color: AppColors.electricBlue,
                label: 'TikTok Link',
                onTap: () => _showUrlInfo(context, 'TikTok'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'or',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 14),
        PsButton.primary(
          label: 'Choose File',
          icon: Icons.folder_open_rounded,
          onPressed: pick,
        ),
        const SizedBox(height: 14),
        const DemoBanner(
          text:
              'URL retrieval (downloading a remote video) is not bundled in '
              'this build — it needs a backend + transcription service. Import '
              'the file or a transcript instead.',
        ),
        const SizedBox(height: 16),
        PsSectionHeader(
          title: 'Sample videos',
          trailing: TextButton(
            onPressed: pick,
            child: const Text('Choose file'),
          ),
        ),
        SizedBox(
          height: 78,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: pick,
                    child: PlaceholderThumbnail(
                      width: 120,
                      height: 72,
                      seed: i,
                      label: 'Sample ${i + 1}',
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (project != null) ...[
          const SizedBox(height: 18),
          PsSectionHeader(title: 'Current project'),
          PsGlassCard(
            child: Row(
              children: [
                PlaceholderThumbnail(
                  width: 64,
                  height: 50,
                  seed: project.id.hashCode.abs(),
                  label: '',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        project.media?.probedOk == true
                            ? '${project.media!.width}×${project.media!.height} • '
                                  '${project.media!.durationMs ~/ 1000}s'
                            : (project.media?.probeNote ??
                                  'metadata unavailable'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.55,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 12),
          _Notice(text: state.error!),
        ],
      ],
    );
  }

  void _showUrlInfo(BuildContext context, String platform) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$platform link import'),
        content: const Text(
          'URL retrieval is not bundled in this build (it needs a backend + '
          'transcription service and must respect platform terms). Import the '
          'file with Choose File, or paste a transcript in the Script step.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: color, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: theme.colorScheme.onSurface,
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.8)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      color: AppColors.danger.withValues(alpha: 0.12),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 16,
          color: AppColors.danger,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}
