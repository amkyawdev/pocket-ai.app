import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/core/designsystem/widgets/demo_banner.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';

/// Subtitle Studio (sample design): SRT Upload / AI Translate / Editor tabs,
/// language selection, animated subtitle presets and Apply.
class SubtitleStudioScreen extends ConsumerStatefulWidget {
  const SubtitleStudioScreen({super.key});
  @override
  ConsumerState<SubtitleStudioScreen> createState() =>
      _SubtitleStudioScreenState();
}

class _SubtitleStudioScreenState extends ConsumerState<SubtitleStudioScreen> {
  int _tab = 0;
  String _from = 'en';
  String _to = 'my';
  String _style = 'bordered';

  static const _langs = {
    'en': 'English',
    'my': 'Myanmar',
    'es': 'Spanish',
    'fr': 'French',
    'id': 'Indonesian',
    'th': 'Thai',
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    if (project == null) {
      return EmptyState(
        icon: Icons.closed_caption_outlined,
        title: 'No project selected',
        message: 'Open a project to generate and style subtitles.',
        actionLabel: 'Go to recap',
        onAction: () => context.go(GoRoutes.movieRecap),
      );
    }

    final script = project.script;
    final cueCount = script?.scenes.length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('SRT Upload')),
              ButtonSegment(value: 1, label: Text('AI Translate')),
              ButtonSegment(value: 2, label: Text('Editor')),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              if (_tab == 0) ...[
                InkWell(
                  onTap: () => controller.exportSubtitles(),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 28,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: AppColors.violet.withValues(alpha: 0.08),
                      border: Border.all(
                        color: AppColors.darkActiveBorder.withValues(
                          alpha: 0.6,
                        ),
                        width: 1.4,
                      ),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_upload_outlined,
                          size: 32,
                          color: AppColors.violetBright,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Upload SRT File',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'or Drag & Drop — supports .srt, .vtt',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const DemoBanner(
                  text:
                      'Generate SRT from your recap script, or open the '
                      'Subtitles feature to import an external .srt/.vtt file.',
                ),
                const SizedBox(height: 12),
                PsButton.primary(
                  label: script == null
                      ? 'Generate script first'
                      : 'Convert script → SRT',
                  icon: Icons.subtitles_outlined,
                  onPressed: script == null
                      ? null
                      : () async {
                          final path = await controller.exportSubtitles();
                          if (path != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Exported SRT: $path')),
                            );
                          }
                        },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => context.go(GoRoutes.editor),
                  icon: const Icon(Icons.file_open_outlined, size: 18),
                  label: const Text('Open Subtitles feature (import SRT/VTT)'),
                ),
              ] else if (_tab == 1) ...[
                PsGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Language',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _langDrop(
                              value: _from,
                              onChanged: (v) => setState(() => _from = v),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(Icons.arrow_forward_rounded, size: 18),
                          ),
                          Expanded(
                            child: _langDrop(
                              value: _to,
                              onChanged: (v) => setState(() => _to = v),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const DemoBanner(
                  text:
                      'AI translation runs through your configured provider (API '
                      'Keys & Recap Model). Open the Subtitles feature to translate '
                      '— nothing is faked here.',
                ),
                const SizedBox(height: 12),
                PsButton.primary(
                  label: 'AI Translate ($cueCount cues)',
                  icon: Icons.translate_rounded,
                  onPressed: () => context.go(GoRoutes.editor),
                ),
              ] else ...[
                PsSectionHeader(
                  title: 'Animated subtitles',
                  trailing: Text(
                    '$cueCount cues',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.55,
                      ),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final style in const [
                      'flat',
                      'bordered',
                      'background',
                      'glow',
                      'pop-in',
                    ])
                      ChoiceChip(
                        label: Text(style),
                        selected: _style == style,
                        onSelected: (_) => setState(() => _style = style),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (script == null)
                  const Text('No cues yet — generate a script first.')
                else
                  for (var i = 0; i < script.scenes.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PsGlassCard(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(7),
                                color: AppColors.violet.withValues(alpha: 0.16),
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: AppColors.violetBright,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                script.scenes[i].subtitle.isNotEmpty
                                    ? script.scenes[i].subtitle
                                    : script.scenes[i].narration,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
        if (_tab == 2)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PsButton.primary(
                label: 'Apply',
                icon: Icons.check_rounded,
                onPressed: () async {
                  final path = await controller.exportSubtitles();
                  if (path != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Applied — SRT at $path')),
                    );
                  }
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _langDrop({
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        items: [
          for (final e in _langs.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => v != null ? onChanged(v) : null,
      ),
    );
  }
}
