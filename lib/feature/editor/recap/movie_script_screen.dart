import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/core/model/recap_script.dart';
import 'package:pocket_studio/core/designsystem/widgets/placeholder_thumbnail.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/feature/editor/recap/movie_recap_controller.dart';

/// Recap Script Editor (sample design): Script / Timeline tabs, AI Rewrite,
/// word count and Scene Mapping.
class MovieScriptScreen extends ConsumerStatefulWidget {
  const MovieScriptScreen({super.key});
  @override
  ConsumerState<MovieScriptScreen> createState() => _MovieScriptScreenState();
}

class _MovieScriptScreenState extends ConsumerState<MovieScriptScreen> {
  int _tab = 0;
  final _transcript = TextEditingController();
  bool _busy = false;
  String? _transcriptProjectId;

  @override
  void dispose() {
    _transcript.dispose();
    super.dispose();
  }

  Future<void> _generate(BuildContext context, {required bool demo}) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(movieRecapControllerProvider.notifier)
          .regenerateScript(demo: demo);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${demo ? 'Demo' : 'Generation'} failed: '
              '${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    if (project == null) {
      return EmptyState(
        icon: Icons.notes_outlined,
        title: 'No project selected',
        message: 'Import a video or transcript to start the recap script.',
        actionLabel: 'Go to import',
        onAction: () => context.go(GoRoutes.movieImport),
      );
    }

    if (_transcriptProjectId != project.id) {
      _transcriptProjectId = project.id;
      _transcript.text = project.transcript ?? '';
    }
    final script = project.script;
    final narration =
        script?.scenes
            .map((s) => s.narration)
            .where((s) => s.isNotEmpty)
            .join(' ') ??
        '';
    final words = narration.isEmpty
        ? 0
        : narration.split(RegExp(r'\s+')).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Script')),
              ButtonSegment(value: 1, label: Text('Timeline')),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            children: [
              if (_tab == 0) ...[
                PsGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Recap script',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$words / 5000',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        constraints: const BoxConstraints(minHeight: 120),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                        ),
                        child: Text(
                          narration.isEmpty
                              ? 'No script yet — generate one below.'
                              : narration,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                            fontStyle: narration.isEmpty
                                ? FontStyle.italic
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _generate(context, demo: false),
                              icon: const Icon(
                                Icons.auto_awesome_rounded,
                                size: 18,
                              ),
                              label: const Text('AI Rewrite'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _generate(context, demo: true),
                              icon: const Icon(
                                Icons.science_outlined,
                                size: 18,
                              ),
                              label: const Text('Demo'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PsSectionHeader(title: 'Source transcript'),
                TextField(
                  controller: _transcript,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Transcript',
                    alignLabelWithHint: true,
                    hintText: 'Paste spoken content for provider generation.',
                  ),
                ),
                const SizedBox(height: 10),
                PsButton.primary(
                  label: _busy ? 'Generating…' : 'Generate script',
                  icon: Icons.auto_awesome_rounded,
                  loading: _busy,
                  onPressed: _busy
                      ? null
                      : () async {
                          await controller.updateTranscript(_transcript.text);
                          if (context.mounted) await _generate(context, demo: false);
                        },
                ),
                const SizedBox(height: 10),
              ] else ...[
                PsSectionHeader(
                  title: 'Scene Mapping',
                  trailing: Text(
                    script == null ? '' : '${script.scenes.length} scenes',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.55,
                      ),
                    ),
                  ),
                ),
                if (script == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Generate a script to see the scene mapping.'),
                  )
                else
                  for (final scene in script.scenes)
                    _SceneRow(
                      scene: scene,
                      onEdit: () => _editScene(
                        context,
                        controller,
                        project.id,
                        script,
                        scene,
                      ),
                    ),
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: PsButton.primary(
              label: 'Continue to Editor',
              icon: Icons.arrow_forward_rounded,
              onPressed: () => context.go(GoRoutes.editor),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editScene(
    BuildContext context,
    MovieRecapController controller,
    String projectId,
    RecapScript script,
    RecapScene scene,
  ) async {
    final nar = TextEditingController(text: scene.narration);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Scene ${scene.index}'),
        content: TextField(
          controller: nar,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Narration'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final scenes = [...script.scenes];
      scenes[scene.index - 1] = scenes[scene.index - 1].copyWith(
        narration: nar.text.trim(),
      );
      final state = ref.read(movieRecapControllerProvider);
      final project = state.current;
      if (project != null) {
        await controller.saveProject(
          project.copyWith(script: script.copyWith(scenes: scenes)),
        );
      }
    }
    nar.dispose();
  }
}

class _SceneRow extends StatelessWidget {
  const _SceneRow({required this.scene, required this.onEdit});
  final RecapScene scene;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PsGlassCard(
        onTap: onEdit,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            PlaceholderThumbnail(
              width: 64,
              height: 46,
              seed: scene.index,
              label: '',
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scene.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${TimeFormat.timecode(scene.startMs)} — '
                    '${TimeFormat.timecode(scene.startMs + scene.durationMs)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.electricBlueBright,
                      fontSize: 10.5,
                    ),
                  ),
                  if (scene.narration.isNotEmpty)
                    Text(
                      scene.narration,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.edit_outlined, size: 16),
          ],
        ),
      ),
    );
  }
}
