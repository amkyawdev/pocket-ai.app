import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/widgets/compact_action_button.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/ps_button.dart';
import '../../services/editing/timeline_controller.dart';
import '../../services/recap/source_validator.dart';
import 'recap_controller.dart';
import '../../core/utils/time_format.dart';
import '../../shared/models/recap_script.dart';

class GenerateRecapScreen extends ConsumerWidget {
  const GenerateRecapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(recapControllerProvider);
    final controller = ref.read(recapControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (state.script != null && !state.generating)
          _ScriptResult(script: state.script!, demo: state.lastDemo)
        else ...[
          const SizedBox(height: 6),
          if (state.generating)
            _GeneratingView(progress: state.demoProgress)
          else ...[
            _TitleField(initial: state.title, onChanged: controller.setTitle),
            const SizedBox(height: 18),
            _SourceSection(state: state),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              _ErrorCard(message: state.error!),
            ],
            const SizedBox(height: 18),
            _LanguageSelector(
              language: state.language,
              onChanged: controller.setLanguage,
            ),
            const SizedBox(height: 22),
            PsButton.primary(
              label: 'Generate recap script',
              icon: Icons.auto_awesome_rounded,
              onPressed: state.source == null
                  ? null
                  : () => controller.generate(
                      title: state.title.trim().isEmpty
                          ? 'Untitled recap'
                          : state.title.trim(),
                      language: state.language,
                    ),
            ),
            const SizedBox(height: 10),
            PsButton.secondary(
              label: 'Demo generate (no API)',
              icon: Icons.science_outlined,
              onPressed: state.source == null
                  ? null
                  : () => controller.generate(
                      title: state.title.trim().isEmpty
                          ? 'Untitled recap'
                          : state.title.trim(),
                      language: state.language,
                      demo: true,
                    ),
            ),
            const SizedBox(height: 14),
            const DemoBanner(
              text:
                  'Scenes from a URL cannot be fetched without a backend — '
                  'upload your file or paste a transcript, then pick a model in '
                  'API Keys & Recap Model for real generation.',
            ),
          ],
        ],
      ],
    );
  }
}

class _TitleField extends StatelessWidget {
  const _TitleField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: initial,
    onChanged: onChanged,
    textInputAction: TextInputAction.next,
    decoration: const InputDecoration(
      labelText: 'Recap title',
      prefixIcon: Icon(Icons.title_rounded, size: 20),
    ),
  );
}

class _SourceSection extends ConsumerWidget {
  const _SourceSection({required this.state});

  final RecapState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(recapControllerProvider.notifier);
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Source',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _SourceTab(
                icon: Icons.link_rounded,
                label: 'YouTube',
                selected: state.sourceType == RecapSourceType.youtube,
                onTap: () => controller.setSourceType(RecapSourceType.youtube),
              ),
              const SizedBox(width: 8),
              _SourceTab(
                icon: Icons.music_video_rounded,
                label: 'TikTok',
                selected: state.sourceType == RecapSourceType.tiktok,
                onTap: () => controller.setSourceType(RecapSourceType.tiktok),
              ),
              const SizedBox(width: 8),
              _SourceTab(
                icon: Icons.upload_file_rounded,
                label: 'Upload',
                selected:
                    state.sourceType == RecapSourceType.video ||
                    state.sourceType == RecapSourceType.image,
                onTap: () => controller.pickLocalFile(),
              ),
              const SizedBox(width: 8),
              _SourceTab(
                icon: Icons.notes_rounded,
                label: 'Transcript',
                selected: state.sourceType == RecapSourceType.transcript,
                onTap: () =>
                    controller.setSourceType(RecapSourceType.transcript),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (state.sourceType == RecapSourceType.youtube)
            _UrlField(
              label: 'YouTube URL (watch / shorts)',
              initial: state.sourceUrl ?? '',
              onChanged: controller.setSourceUrl,
              isTiktok: false,
            )
          else if (state.sourceType == RecapSourceType.tiktok)
            _UrlField(
              label: 'TikTok URL',
              initial: state.sourceUrl ?? '',
              onChanged: controller.setSourceUrl,
              isTiktok: true,
            )
          else if (state.sourceType == RecapSourceType.transcript)
            _TranscriptField(
              initial: state.sourceTranscript ?? '',
              onChanged: controller.setTranscript,
            )
          else if (state.sourcePath != null)
            _PickedFileRow(
              fileName: state.sourceFileName ?? state.sourcePath!,
              onClear: () {
                ref
                    .read(recapControllerProvider.notifier)
                    .copyWithSourceReset();
              },
            ),
          if (state.sourceType == RecapSourceType.youtube ||
              state.sourceType == RecapSourceType.tiktok) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: AppColors.amber.withValues(alpha: 0.10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppColors.amber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'URL retrieval is not bundled in this build (see docs). '
                      'Paste the transcript below so the recap model can work '
                      'with the actual content.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.amber, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _TranscriptField(
              initial: state.sourceTranscript ?? '',
              onChanged: controller.setTranscript,
            ),
          ],
        ],
      ),
    );
  }
}

class _TranscriptField extends StatelessWidget {
  const _TranscriptField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: initial,
    onChanged: onChanged,
    minLines: 4,
    maxLines: 8,
    decoration: const InputDecoration(
      labelText: 'Transcript text',
      alignLabelWithHint: true,
      hintText: 'Paste the spoken content here…',
    ),
  );
}

class _UrlField extends StatelessWidget {
  const _UrlField({
    required String label,
    required String initial,
    required ValueChanged<String> onChanged,
    required this.isTiktok,
  }) : _label = label,
       _initial = initial,
       _onChanged = onChanged;

  final String _label;
  final String _initial;
  final ValueChanged<String> _onChanged;
  final bool isTiktok;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: _initial,
    onChanged: _onChanged,
    keyboardType: TextInputType.url,
    autocorrect: false,
    decoration: InputDecoration(labelText: _label),
  );
}

class _SourceTab extends StatelessWidget {
  const _SourceTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Material(
        color: selected
            ? AppColors.electricBlue.withValues(alpha: 0.16)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? AppColors.electricBlue
                      : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.electricBlue
                          : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PickedFileRow extends StatelessWidget {
  const _PickedFileRow({required this.fileName, required this.onClear});
  final String fileName;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: AppColors.aqua.withValues(alpha: 0.10),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 18,
            color: AppColors.aqua,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}

class _LanguageSelector extends StatelessWidget {
  const _LanguageSelector({required this.language, required this.onChanged});
  final String language;
  final ValueChanged<String> onChanged;

  static const languages = <String, String>{
    'en': 'English',
    'es': 'Español',
    'fr': 'Français',
    'id': 'Bahasa Indonesia',
    'my': 'မြန်မာ',
    'th': 'ไทย',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          'Output language',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        DropdownButton<String>(
          value: language,
          underline: const SizedBox(),
          items: [
            for (final entry in languages.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}

class _GeneratingView extends ConsumerWidget {
  const _GeneratingView({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return GlowCard(
      glow: true,
      child: Column(
        children: [
          const SizedBox(height: 8),
          const SizedBox(
            height: 34,
            width: 34,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 14),
          Text(
            'Generating your recap…',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            progress > 0
                ? '${(progress * 100).round()}% (demo step)'
                : 'Extracting beats, planning shots, writing narration…',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CompactActionButton(
                icon: Icons.stop_rounded,
                label: 'Cancel',
                danger: true,
                onPressed: () =>
                    ref.read(recapControllerProvider.notifier).cancel(),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ScriptResult extends ConsumerWidget {
  const _ScriptResult({required this.script, required this.demo});
  final RecapScript script;
  final bool demo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(recapControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        if (demo)
          const DemoBanner(
            text: 'This is a demo script — no model was called.',
          ),
        const SizedBox(height: 14),
        Text(
          'Recap script',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${script.scenes.length} scenes • ${TimeFormat.clock(script.totalDurationMs)} • ${script.language}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        _SceneList(scenes: script.scenes),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: CompactActionButton(
                icon: Icons.movie_creation_outlined,
                label: 'Open in studio',
                onPressed: () {
                  final tl = TimelineController();
                  tl.loadFromScript(script);
                  ref.read(editorSessionProvider.notifier).state = tl;
                  context.go(GoRoutes.editor);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CompactActionButton(
                icon: Icons.refresh_rounded,
                label: 'Regenerate',
                onPressed: () {
                  ref.invalidate(projectsProvider);
                  controller.replaceWithIdle();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CompactActionButton(
                icon: Icons.delete_outline_rounded,
                label: 'Discard',
                onPressed: controller.replaceWithIdle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SceneList extends StatelessWidget {
  const _SceneList({required this.scenes});
  final List<RecapScene> scenes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final scene in scenes)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: AppColors.violet.withValues(alpha: 0.16),
                  ),
                  child: Text(
                    '${scene.index}',
                    style: const TextStyle(
                      color: AppColors.violetBright,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scene.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (scene.visuals.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          scene.visuals,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ],
                      if (scene.narration.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.record_voice_over_rounded,
                              size: 14,
                              color: AppColors.pink,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                scene.narration,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (scene.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.subtitles_outlined,
                              size: 14,
                              color: AppColors.aqua,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                scene.subtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.aqua,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.danger.withValues(alpha: 0.12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.danger, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}
