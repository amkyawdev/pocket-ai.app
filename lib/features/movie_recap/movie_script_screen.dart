import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/models/recap_script.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/ps_button.dart';
import '../../shared/widgets/state_views.dart';

class MovieScriptScreen extends ConsumerStatefulWidget {
  const MovieScriptScreen({super.key});

  @override
  ConsumerState<MovieScriptScreen> createState() => _MovieScriptScreenState();
}

class _MovieScriptScreenState extends ConsumerState<MovieScriptScreen> {
  final _transcript = TextEditingController();
  bool _busy = false;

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

    final script = project.script;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          'Recap Script Generator',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Narration for your selected scenes, editable section by section.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 16),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Source transcript',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _transcript..text = project.transcript ?? '',
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'Transcript',
                  alignLabelWithHint: true,
                  hintText:
                      'Paste the spoken content. Generation uses the provider '
                      'you configured (or a labelled demo).',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: PsButton.primary(
                      label: _busy ? 'Generating…' : 'Generate (provider)',
                      icon: Icons.auto_awesome_rounded,
                      loading: _busy,
                      onPressed: _busy
                          ? null
                          : () async {
                              await controller.updateTranscript(
                                _transcript.text,
                              );
                              await _generate(context, demo: false);
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PsButton.secondary(
                      label: 'Demo',
                      icon: Icons.science_outlined,
                      onPressed: _busy
                          ? null
                          : () async {
                              await controller.updateTranscript(
                                _transcript.text,
                              );
                              await _generate(context, demo: true);
                            },
                    ),
                  ),
                ],
              ),
              if (project.transcript == null) ...[
                const SizedBox(height: 10),
                const DemoBanner(
                  text:
                      'No transcript saved yet. Real provider generation '
                      'needs a transcript; the demo generator produces a '
                      'labelled sample either way.',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Script',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        if (script == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('No script yet — generate one above.'),
          )
        else ...[
          if (script.modelId == 'demo')
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: DemoBanner(
                text: 'This script is a demo — no model was called.',
              ),
            ),
          Text(
            '${script.scenes.length} scenes • ${script.language} • '
            '${script.modelId ?? 'no model'}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          for (final scene in script.scenes)
            _ScriptSceneTile(
              title: scene.title,
              narration: scene.narration,
              subtitle: scene.subtitle,
              onEdit: () => _editScene(
                context,
                script.scenes[script.scenes.indexOf(scene)],
                (i, n, s) async {
                  final scenes = [...script.scenes];
                  scenes[i] = scenes[i].copyWith(narration: n, subtitle: s);
                  final next = script.copyWith(scenes: scenes);
                  // Round-trip through project persistence.
                  await controller.saveProject(project.copyWith(script: next));
                },
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _editScene(
    BuildContext context,
    RecapScene scene,
    Future<void> Function(int i, String narration, String subtitle) save,
  ) async {
    final nar = TextEditingController(text: scene.narration);
    final sub = TextEditingController(text: scene.subtitle);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit scene ${scene.index}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nar,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Narration'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: sub,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Subtitle'),
              ),
              const SizedBox(height: 12),
              Text(
                '${_time(scene.startMs)} → ${_time(scene.startMs + scene.durationMs)}',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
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
      final idx = scene.index - 1;
      await save(idx, nar.text.trim(), sub.text.trim());
    }
    nar.dispose();
    sub.dispose();
  }

  static String _time(int ms) {
    final s = (ms / 1000).round();
    final m = s ~/ 60;
    final ss = s % 60;
    return '${m.toString().padLeft(2, '0')}:${ss.toString().padLeft(2, '0')}';
  }
}

class _ScriptSceneTile extends StatelessWidget {
  const _ScriptSceneTile({
    required this.title,
    required this.narration,
    required this.subtitle,
    required this.onEdit,
  });

  final String title;
  final String narration;
  final String subtitle;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlowCard(
        padding: const EdgeInsets.all(12),
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Icon(Icons.edit_outlined, size: 16),
              ],
            ),
            if (narration.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                narration,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.aqua,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
