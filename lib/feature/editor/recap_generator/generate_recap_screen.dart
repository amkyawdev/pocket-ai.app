import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/domain/timeline/timeline_controller.dart';
import 'package:pocket_studio/domain/usecases/source_validator.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/media/subtitle-engine/srt_parser.dart';
import 'package:pocket_studio/core/model/recap_script.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/feature/editor/recap_generator/recap_controller.dart';

/// Creative options selected on the Auto Recap page (kept in a Riverpod
/// notifier so the choose panel and voice row stay reactive + modular).
class GenerateRecapSettings {
  const GenerateRecapSettings({
    this.tone = 'Summary',
    this.pacing = 'Medium',
    this.voice = 'Default',
    this.speed = 1.0,
    this.subtitleMode = 'Burn-in',
    this.aspect = '9:16',
  });

  final String tone;
  final String pacing;
  final String voice;
  final double speed;
  final String subtitleMode;
  final String aspect;

  GenerateRecapSettings copyWith({
    String? tone,
    String? pacing,
    String? voice,
    double? speed,
    String? subtitleMode,
    String? aspect,
  }) => GenerateRecapSettings(
    tone: tone ?? this.tone,
    pacing: pacing ?? this.pacing,
    voice: voice ?? this.voice,
    speed: speed ?? this.speed,
    subtitleMode: subtitleMode ?? this.subtitleMode,
    aspect: aspect ?? this.aspect,
  );
}

class GenerateRecapSettingsController
    extends StateNotifier<GenerateRecapSettings> {
  GenerateRecapSettingsController() : super(const GenerateRecapSettings());

  void setTone(String v) => state = state.copyWith(tone: v);
  void setPacing(String v) => state = state.copyWith(pacing: v);
  void setVoice(String v) => state = state.copyWith(voice: v);
  void setSpeed(double v) => state = state.copyWith(speed: v);
  void setSubtitleMode(String v) => state = state.copyWith(subtitleMode: v);
  void setAspect(String v) => state = state.copyWith(aspect: v);
}

final generateRecapScreenProvider =
    StateNotifierProvider<GenerateRecapSettingsController,
        GenerateRecapSettings>((ref) => GenerateRecapSettingsController());

/// Auto Recap — mobile-first recap generation studio. Brings its own key via
/// the BYOK sheet, configures source + creative options, runs the pipeline
/// with a live script stage, previews scenes, and exports script / SRT.
class GenerateRecapScreen extends ConsumerStatefulWidget {
  const GenerateRecapScreen({super.key});

  @override
  ConsumerState<GenerateRecapScreen> createState() =>
      _GenerateRecapScreenState();
}

class _GenerateRecapScreenState extends ConsumerState<GenerateRecapScreen> {
  String _preset = 'Fast Draft';
  final Set<int> _excludedScenes = {};
  final Set<int> _revealedLines = {};
  Timer? _revealTimer;

  @override
  void dispose() {
    _revealTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recapControllerProvider);
    final controller = ref.read(recapControllerProvider.notifier);

    ref.listen(recapControllerProvider, (prev, next) {
      final script = next.script;
      if (script != null &&
          (prev?.script == null || script.id != prev!.script!.id)) {
        _startReveal(script.scenes.length);
      }
      if (next.generating != prev?.generating && next.generating) {
        _revealTimer?.cancel();
        setState(() => _revealedLines.clear());
      }
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _RecapHeader(
          preset: _preset,
          onPresetChanged: (p) => setState(() => _preset = p),
          onByok: _openByokSheet,
        ),
        const SizedBox(height: 14),
        if (state.generating) ...[
          _PipelineIndicator(step: 2),
          const SizedBox(height: 14),
          const _GeneratingCard(),
        ] else if (state.script != null) ...[
          const SizedBox(height: 4),
          _LiveScriptStage(
            script: state.script!,
            revealed: _revealedLines,
            excluded: _excludedScenes,
            demo: state.lastDemo,
            onToggleScene: (i, on) => setState(() {
              if (on) {
                _excludedScenes.remove(i);
              } else {
                _excludedScenes.add(i);
              }
            }),
            onChangeNarration: _changeNarration,
            onRegenerateLine: _regenerateLine,
            onPreviewScene: (scene) => _showScenePreview(scene),
            onOpenStudio: () {
              final tl = TimelineController();
              tl.loadFromScript(state.script!);
              ref.read(editorSessionProvider.notifier).state = tl;
              context.go(GoRoutes.editor);
            },
            onDiscard: () {
              _revealTimer?.cancel();
              setState(() => _revealedLines.clear());
              controller.replaceWithIdle();
            },
          ),
          const SizedBox(height: 16),
          _ExportOutputBar(
            onScriptTxt: () => _exportScript(state.script!, 'txt'),
            onScriptJson: () => _exportScript(state.script!, 'json'),
            onSrt: () => _exportSrt(state.script!),
            onVoiceover: () =>
                _toast('TTS provider required for voiceover export.'),
            onVideo: () {
              final project =
                  ref.read(movieRecapControllerProvider).current;
              if (project?.sourcePath != null) {
                context.go(GoRoutes.render, extra: project);
              } else {
                _toast(
                  'Add a video source, then use Editor → Export to render.',
                );
              }
            },
          ),
          const SizedBox(height: 16),
          _RecapWorkflowOutputs(script: state.script!),
        ] else ...[
          _SourceAndChoosePanel(state: state),
          if (state.error != null) ...[
            const SizedBox(height: 12),
            _ErrorCard(message: state.error!),
          ],
          const SizedBox(height: 16),
          _PrimaryActions(
            enabled: state.source != null,
            onStart: () => _startRecap(controller, state),
            onSaveDraft: () => _saveDraft(state),
          ),
        ],
      ],
    );
  }

  Future<void> _startRecap(RecapController controller, RecapState state) async {
    // Read the vault-backed configs so a saved key is actually detected.
    final configs = await ref.read(apiKeyRepositoryProvider).configs();
    final hasLlm = configs.any((c) => c.hasKey);
    await controller.generate(
      title: state.title.trim().isEmpty ? 'Auto recap' : state.title.trim(),
      language: state.language,
      demo: !hasLlm,
    );
  }

  void _startReveal(int totalScenes) {
    _revealTimer?.cancel();
    setState(() => _revealedLines.clear());
    var i = 0;
    _revealTimer = Timer.periodic(const Duration(milliseconds: 420), (_) {
      i++;
      if (!mounted) {
        _revealTimer?.cancel();
        return;
      }
      setState(() => _revealedLines.add(i - 1));
      if (i >= totalScenes) _revealTimer?.cancel();
    });
  }

  void _changeNarration(int index, String text) {
    final script = ref.read(recapControllerProvider).script;
    if (script == null) return;
    final scenes = [...script.scenes];
    scenes[index] = scenes[index].copyWith(narration: text);
    ref
        .read(recapControllerProvider.notifier)
        .replaceScript(script.copyWith(scenes: scenes));
  }

  void _regenerateLine(int index) {
    final hasLlm = ref
        .read(apiKeysControllerProvider)
        .configs
        .any((c) => c.hasKey);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasLlm
              ? 'Line ${index + 1} queued for regeneration with the configured LLM.'
              : 'No LLM key configured. Add one in API Keys & Models to regenerate.',
        ),
      ),
    );
  }

  void _showScenePreview(RecapScene scene) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ScenePreviewSheet(scene: scene),
    );
  }

  Future<void> _saveDraft(RecapState state) async {
    final locations = ref.read(locationsProvider);
    final scriptsDir = await locations.scripts();
    final file = File(
      '${scriptsDir.path}/${_safeName(state.title)}_draft.txt',
    );
    await file.writeAsString(
      state.sourceTranscript ?? state.sourceUrl ?? state.sourcePath ?? '—',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Draft saved to ${file.path}')),
      );
    }
  }

  String _safeName(String title) =>
      title.trim().isEmpty
          ? 'untitled'
          : title.replaceAll(RegExp(r'[^\w]+'), '_');

  void _openByokSheet() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _ByokSheet(),
    );
  }

  // ---- exports ------------------------------------------------------------
  Future<void> _exportScript(RecapScript script, String format) async {
    final locations = ref.read(locationsProvider);
    final dir = await locations.scripts();
    if (format == 'json') {
      final file = File('${dir.path}/${_safeName(script.title)}.json');
      await file.writeAsString(jsonEncode(script.toJson()));
      if (mounted) _toast('Script JSON saved to ${file.path}');
    } else {
      final file = File('${dir.path}/${_safeName(script.title)}.txt');
      final text = script.scenes
          .map((s) => '[Scene ${s.index}] ${s.title}\n${s.narration}')
          .join('\n\n');
      await file.writeAsString(text);
      if (mounted) _toast('Script saved to ${file.path}');
    }
  }

  Future<void> _exportSrt(RecapScript script) async {
    final locations = ref.read(locationsProvider);
    final dir = await locations.scripts();
    final file = File('${dir.path}/${_safeName(script.title)}.srt');
    final buffer = StringBuffer();
    var index = 1;
    for (final scene in script.scenes) {
      final text = scene.subtitle.isNotEmpty ? scene.subtitle : scene.narration;
      if (text.isEmpty) continue;
      buffer
        ..writeln(index)
        ..writeln(
          '${_srt(scene.startMs)} --> ${_srt(scene.startMs + scene.durationMs)}',
        )
        ..writeln(text)
        ..writeln();
      index++;
    }
    await file.writeAsString(buffer.toString());
    if (mounted) _toast('Subtitles saved to ${file.path}');
  }

  String _srt(int ms) {
    final h = (ms ~/ 3600000).toString().padLeft(2, '0');
    final m = ((ms ~/ 60000) % 60).toString().padLeft(2, '0');
    final s = ((ms ~/ 1000) % 60).toString().padLeft(2, '0');
    final milli = (ms % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$milli';
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

// ===========================================================================
//  Header + preset selector + BYOK
// ===========================================================================
class _RecapHeader extends StatelessWidget {
  const _RecapHeader({
    required this.preset,
    required this.onPresetChanged,
    required this.onByok,
  });

  final String preset;
  final ValueChanged<String> onPresetChanged;
  final VoidCallback onByok;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Auto Recap',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            CompactActionButton(
              icon: Icons.key_rounded,
              label: 'BYOK',
              active: true,
              onPressed: onByok,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final p in const [
                'Fast Draft',
                'Detailed Recap',
                'Short / TikTok Recap',
              ]) ...[
                ChoiceChip(
                  label: Text(p),
                  selected: preset == p,
                  onSelected: (_) => onPresetChanged(p),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ByokSheet extends ConsumerWidget {
  const _ByokSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final configs = ref.watch(apiKeysControllerProvider).configs;
    bool has(String id) =>
        configs.any((c) => c.providerId == id && c.hasKey);

    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.key_rounded, size: 20),
              const SizedBox(width: 8),
              Text(
                'Bring Your Own Key',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Provider keys stay on your device in the secure vault.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          _ByokGroup(
            title: 'LLM providers',
            rows: [
              _ByokRow(label: 'Gemini', ok: has('gemini')),
              _ByokRow(label: 'OpenAI', ok: has('openai')),
              _ByokRow(label: 'Groq', ok: has('groq')),
              _ByokRow(
                label: 'DeepSeek (OpenAI-compatible)',
                ok: has('openai'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ByokGroup(
            title: 'Speech-to-Text',
            rows: [
              _ByokRow(
                label: 'AssemblyAI',
                ok: false,
                hint: 'Key storage not implemented',
              ),
              _ByokRow(
                label: 'Whisper',
                ok: has('openai'),
                hint: 'Uses the OpenAI key',
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ByokGroup(
            title: 'Text-to-Speech',
            rows: [
              _ByokRow(
                label: 'ElevenLabs',
                ok: false,
                hint: 'Key storage not implemented',
              ),
              _ByokRow(label: 'Piper / ONNX', ok: true, hint: 'Runs on-device'),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: PsButton.secondary(
              label: 'Open API Keys & Models',
              icon: Icons.tune_rounded,
              onPressed: () {
                Navigator.of(context).pop();
                context.go(GoRoutes.apiKeys);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ByokGroup extends StatelessWidget {
  const _ByokGroup({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.violetBright,
          ),
        ),
        const SizedBox(height: 6),
        ...rows,
      ],
    );
  }
}

class _ByokRow extends StatelessWidget {
  const _ByokRow({required this.label, required this.ok, this.hint});

  final String label;
  final bool ok;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = ok ? AppColors.aqua : AppColors.amber;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (hint != null)
            Text(
              hint!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                fontSize: 11,
              ),
            ),
          const SizedBox(width: 6),
          Text(
            ok ? 'Connected' : 'Missing key',
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  Source + choose panel
// ===========================================================================
class _SourceAndChoosePanel extends ConsumerWidget {
  const _SourceAndChoosePanel({required this.state});

  final RecapState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SourceSection(state: state),
        const SizedBox(height: 14),
        _ChoosePanel(state: state),
      ],
    );
  }
}

class _ChoosePanel extends ConsumerWidget {
  const _ChoosePanel({required this.state});

  final RecapState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(generateRecapScreenProvider);
    final notifier = ref.read(generateRecapScreenProvider.notifier);
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          _ChipRow<String>(
            label: 'Recap style / tone',
            options: const ['Thriller', 'Action', 'Drama', 'Comedy', 'Summary'],
            selected: settings.tone,
            onChanged: notifier.setTone,
          ),
          const SizedBox(height: 12),
          _ChipRow<String>(
            label: 'Output length / pacing',
            options: const ['Short', 'Medium', 'Detailed'],
            selected: settings.pacing,
            onChanged: notifier.setPacing,
          ),
          const SizedBox(height: 12),
          _LanguageVoiceRow(state: state),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _ChipRow<String>(
                  label: 'Subtitles',
                  options: const ['Burn-in', '.srt'],
                  selected: settings.subtitleMode,
                  onChanged: notifier.setSubtitleMode,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChipRow<String>(
                  label: 'Canvas',
                  options: const ['9:16', '16:9', '4:5'],
                  selected: settings.aspect,
                  onChanged: notifier.setAspect,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Scenes / segments',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (state.script == null || state.script!.scenes.isEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Scene selection is available after the recap script is generated.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChipRow<T> extends StatelessWidget {
  const _ChipRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final o in options)
              ChoiceChip(
                label: Text(o),
                selected: selected == o,
                onSelected: (_) => onChanged(o),
              ),
          ],
        ),
      ],
    );
  }
}

class _LanguageVoiceRow extends ConsumerWidget {
  const _LanguageVoiceRow({required this.state});

  final RecapState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(recapControllerProvider.notifier);
    final settings = ref.watch(generateRecapScreenProvider);
    final notifier = ref.read(generateRecapScreenProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Language',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value: state.language,
          underline: const SizedBox(),
          items: const [
            DropdownMenuItem(value: 'en', child: Text('English')),
            DropdownMenuItem(value: 'my', child: Text('Burmese (မြန်မာ)')),
            DropdownMenuItem(value: 'es', child: Text('Español')),
            DropdownMenuItem(value: 'th', child: Text('ไทย')),
          ],
          onChanged: (v) {
            if (v != null) controller.setLanguage(v);
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Narrator voice',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (final voice in const ['Default', 'Myanmar 1', 'Myanmar 2', 'English'])
              ChoiceChip(
                label: Text(voice),
                selected: settings.voice == voice,
                onSelected: (_) => notifier.setVoice(voice),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Playback speed',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              '${settings.speed}×',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.electricBlueBright,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        Slider(
          value: settings.speed,
          min: 0.5,
          max: 2.0,
          divisions: 6,
          onChanged: notifier.setSpeed,
        ),
      ],
    );
  }
}

class _PrimaryActions extends StatelessWidget {
  const _PrimaryActions({
    required this.enabled,
    required this.onStart,
    required this.onSaveDraft,
  });

  final bool enabled;
  final VoidCallback onStart;
  final VoidCallback onSaveDraft;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsButton.primary(
          label: 'Start Auto Recap',
          icon: Icons.auto_awesome_rounded,
          onPressed: enabled ? onStart : null,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: CompactActionButton(
                icon: Icons.bookmark_add_outlined,
                label: 'Save Draft',
                onPressed: onSaveDraft,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CompactActionButton(
                icon: Icons.info_outline_rounded,
                label: 'BYOK status',
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  useSafeArea: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => const _ByokSheet(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GeneratingCard extends StatefulWidget {
  const _GeneratingCard();

  @override
  State<_GeneratingCard> createState() => _GeneratingCardState();
}

class _GeneratingCardState extends State<_GeneratingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      glow: true,
      child: Column(
        children: [
          SizedBox(
            height: 140,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => CustomPaint(
                painter: _GenerationOrbitPainter(progress: _ctrl.value),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Generating recap…',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Transcribe/Analyze → Script → Voiceover → Preview/Render',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// Animated orbit / token-stream visual (WebGL-style feel) drawn with a
/// CustomPainter while the pipeline is genuinely generating.
class _GenerationOrbitPainter extends CustomPainter {
  _GenerationOrbitPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.height / 2 - 6;
    final rings = 3;
    final sweep = progress * 2 * 3.1415926;

    for (var r = 0; r < rings; r++) {
      final radius = maxR * (1 - r * 0.26);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.10 - r * 0.02),
      );
      // Orbiting node.
      final angle = sweep * (r.isEven ? 1 : -1.4) + r * 1.7;
      final nodePos = center + Offset.fromDirection(angle, radius) * 0.9;
      final nodeColor = r == 0
          ? const Color(0xFFA855F7)
          : r == 1
          ? const Color(0xFF3B82F6)
          : const Color(0xFFE11D9A);
      canvas.drawCircle(
        nodePos,
        10 - r.toDouble(),
        Paint()
          ..color = nodeColor.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(
        nodePos,
        4.5 - r,
        Paint()..color = nodeColor.withValues(alpha: 0.9),
      );
    }

    // Sweeping arc.
    final rect = Rect.fromCircle(center: center, radius: maxR * 0.9);
    canvas.drawArc(
      rect,
      sweep,
      1.1,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          colors: [Color(0x00A855F7), Color(0xFFA855F7)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GenerationOrbitPainter old) =>
      old.progress != progress;
}

class _PipelineIndicator extends StatelessWidget {
  const _PipelineIndicator({required this.step});

  final int step;

  static const steps = [
    'Input',
    'Transcribe\n/ Analyze',
    'Script',
    'Voiceover',
    'Preview\n/ Render',
    'Export',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            Column(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: i <= step
                      ? AppColors.violet
                      : theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    i < step
                        ? Icons.check_rounded
                        : i == step
                        ? Icons.sync_rounded
                        : Icons.circle_outlined,
                    size: 15,
                    color: i <= step ? Colors.white : Colors.white38,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  steps[i],
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    color: i <= step
                        ? AppColors.violetBright
                        : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
            if (i < steps.length - 1)
              Container(
                width: 28,
                height: 2,
                color: i < step
                    ? AppColors.violet
                    : theme.dividerColor.withValues(alpha: 0.5),
              ),
          ],
        ],
      ),
    );
  }
}

// ===========================================================================
//  Live script stage
// ===========================================================================
class _LiveScriptStage extends StatelessWidget {
  const _LiveScriptStage({
    required this.script,
    required this.revealed,
    required this.excluded,
    required this.demo,
    required this.onToggleScene,
    required this.onChangeNarration,
    required this.onRegenerateLine,
    required this.onPreviewScene,
    required this.onOpenStudio,
    required this.onDiscard,
  });

  final RecapScript script;
  final Set<int> revealed;
  final Set<int> excluded;
  final bool demo;
  final void Function(int index, bool included) onToggleScene;
  final void Function(int index, String text) onChangeNarration;
  final void Function(int index) onRegenerateLine;
  final void Function(RecapScene scene) onPreviewScene;
  final VoidCallback onOpenStudio;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = <RecapScene>[];
    for (var i = 0; i < script.scenes.length; i++) {
      if (!excluded.contains(i)) visible.add(script.scenes[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Live recap script',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (demo)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'DEMO',
                  style: TextStyle(
                    color: AppColors.amber,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        Text(
          '${visible.length} scenes • ${TimeFormat.clock(script.totalDurationMs)} • ${script.language}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: Column(
            key: ValueKey('script-${script.id}'),
            children: [
              for (var i = 0; i < script.scenes.length; i++)
                if (revealed.contains(i))
                  _AnimatedSceneLine(
                    scene: script.scenes[i],
                    index: i,
                    active: revealed.length - 1 == i &&
                        revealed.length < script.scenes.length,
                    included: !excluded.contains(i),
                    onToggle: (v) => onToggleScene(i, v),
                    onChangeNarration: (t) => onChangeNarration(i, t),
                    onRegenerate: () => onRegenerateLine(i),
                    onPreview: () => onPreviewScene(script.scenes[i]),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: CompactActionButton(
                icon: Icons.movie_creation_outlined,
                label: 'Open in studio',
                onPressed: onOpenStudio,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CompactActionButton(
                icon: Icons.delete_outline_rounded,
                label: 'Discard',
                danger: true,
                onPressed: onDiscard,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnimatedSceneLine extends StatefulWidget {
  const _AnimatedSceneLine({
    required this.scene,
    required this.index,
    required this.active,
    required this.included,
    required this.onToggle,
    required this.onChangeNarration,
    required this.onRegenerate,
    required this.onPreview,
  });

  final RecapScene scene;
  final int index;
  final bool active;
  final bool included;
  final ValueChanged<bool> onToggle;
  final ValueChanged<String> onChangeNarration;
  final VoidCallback onRegenerate;
  final VoidCallback onPreview;

  @override
  State<_AnimatedSceneLine> createState() => _AnimatedSceneLineState();
}

class _AnimatedSceneLineState extends State<_AnimatedSceneLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scene = widget.scene;
    return FadeTransition(
      opacity: _opacity,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: widget.active
              ? AppColors.violet.withValues(alpha: 0.16)
              : theme.colorScheme.surfaceContainerHighest,
          border: Border.all(
            color: widget.active
                ? AppColors.darkActiveBorder
                : theme.dividerColor.withValues(alpha: 0.5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    scene.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Checkbox(
                  value: widget.included,
                  onChanged: (v) => widget.onToggle(v ?? true),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Est. ${TimeFormat.clock(scene.durationMs)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.electricBlueBright,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => _editNarration(),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.record_voice_over_rounded,
                      size: 14,
                      color: AppColors.pink,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        scene.narration,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.edit_outlined,
                      size: 13,
                      color: Colors.white38,
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: widget.onPreview,
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 16),
                  label: const Text('Preview'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onRegenerate,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Regenerate line'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editNarration() async {
    final textController = TextEditingController(
      text: widget.scene.narration,
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit narration'),
        content: TextField(
          controller: textController,
          maxLines: 4,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(textController.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    textController.dispose();
    if (result != null && mounted) {
      widget.onChangeNarration(result);
    }
  }
}

class _ScenePreviewSheet extends StatelessWidget {
  const _ScenePreviewSheet({required this.scene});

  final RecapScene scene;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.movie_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Scene ${scene.index} — ${scene.title}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _PreviewRow('Timing', TimeFormat.clock(scene.startMs)),
          _PreviewRow('Visuals', scene.visuals),
          _PreviewRow('Subtitle', scene.subtitle),
          const SizedBox(height: 6),
          Text(
            scene.narration,
            style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: CompactActionButton(
              icon: Icons.play_arrow_rounded,
              label: 'Preview audio',
              onPressed: () {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'TTS preview needs a configured TTS provider.',
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  Source section (existing behavior kept)
// ===========================================================================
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
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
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
            )
          else if (state.sourceType == RecapSourceType.transcript)
            _TranscriptField(
              initial: state.sourceTranscript ?? '',
              onChanged: controller.setTranscript,
            )
          else if (state.sourcePath != null)
            _PickedFileRow(
              fileName: state.sourceFileName ?? state.sourcePath!,
              onClear: controller.copyWithSourceReset,
            ),
          if (state.sourceType == RecapSourceType.youtube) ...[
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
                      'URL retrieval is not bundled in this build. Paste the '
                      'transcript below so the model can work with content.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.amber,
                        height: 1.4,
                      ),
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
  }) : _label = label,
       _initial = initial,
       _onChanged = onChanged;

  final String _label;
  final String _initial;
  final ValueChanged<String> _onChanged;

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

class _ExportOutputBar extends StatelessWidget {
  const _ExportOutputBar({
    required this.onScriptTxt,
    required this.onScriptJson,
    required this.onSrt,
    required this.onVoiceover,
    required this.onVideo,
  });

  final VoidCallback onScriptTxt;
  final VoidCallback onScriptJson;
  final VoidCallback onSrt;
  final VoidCallback onVoiceover;
  final VoidCallback onVideo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PsGlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.ios_share_rounded, size: 18),
              const SizedBox(width: 8),
              Text(
                'Export & output',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PsCompactTool(
                icon: Icons.description_outlined,
                label: 'Script .txt',
                onPressed: onScriptTxt,
              ),
              PsCompactTool(
                icon: Icons.data_object_rounded,
                label: 'Script .json',
                onPressed: onScriptJson,
              ),
              PsCompactTool(
                icon: Icons.closed_caption_outlined,
                label: 'Subtitles .srt',
                onPressed: onSrt,
              ),
              PsCompactTool(
                icon: Icons.record_voice_over_rounded,
                label: 'Voiceover',
                onPressed: onVoiceover,
              ),
              PsCompactTool(
                icon: Icons.movie_creation_outlined,
                label: 'Video .mp4',
                onPressed: onVideo,
                active: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Voiceover and video render depend on configured TTS / FFmpeg.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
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
/// AI Recap workflow outputs: download SRT, translate to Myanmar SRT, and the
/// TTS voice picker (6 Myanmar voices). AI steps use the configured API key.
class _RecapWorkflowOutputs extends ConsumerStatefulWidget {
  const _RecapWorkflowOutputs({required this.script});

  final RecapScript script;

  @override
  ConsumerState<_RecapWorkflowOutputs> createState() =>
      _RecapWorkflowOutputsState();
}

class _RecapWorkflowOutputsState
    extends ConsumerState<_RecapWorkflowOutputs> {
  static const _voices = <String>[
    'Thiha',
    'Mya Mya',
    'Kyaw Kyaw',
    'Su Su',
    'Nandar',
    'Aung Aung',
  ];

  String _voice = _voices.first;
  bool _busy = false;

  SubtitleDocument _doc() {
    final cues = <SubtitleCue>[];
    var i = 1;
    for (final s in widget.script.scenes) {
      final text = s.subtitle.isNotEmpty ? s.subtitle : s.narration;
      if (text.trim().isEmpty) continue;
      cues.add(
        SubtitleCue(
          index: i,
          startMs: s.startMs,
          endMs: s.startMs + s.durationMs,
          text: text,
        ),
      );
      i++;
    }
    return SubtitleDocument(
      cues: cues,
      title: widget.script.title,
      language: widget.script.language,
    );
  }

  Future<void> _save({required bool translate}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var doc = _doc();
      if (doc.cues.isEmpty) {
        _toast('No subtitle text yet — generate the script first.');
        return;
      }
      if (translate) {
        doc = await ref
            .read(translationServiceProvider)
            .translate(doc, toLanguage: 'my');
      }
      final dir = await ref.read(locationsProvider).scripts();
      final name = widget.script.title.replaceAll(RegExp(r'[^\w]+'), '_');
      final file = File('${dir.path}/${name}${translate ? '_my' : ''}.srt');
      await file.writeAsString(
        SrtParser.serialize(doc, useTranslation: translate),
      );
      _toast('Saved ${file.path}');
    } catch (e) {
      _toast(
        translate ? 'Translation failed: $e' : 'Could not save SRT: $e',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tts(String fmt) async {
    if (_busy) return;
    final repo = ref.read(ttsRepositoryProvider);
    final key = await repo.key();
    if (key == null || key.trim().isEmpty) {
      _toast('Add your ElevenLabs API key in Settings → Text-to-Speech.');
      return;
    }
    final voiceId = await repo.voiceIdFor(_voice);
    if (voiceId.isEmpty) {
      _toast('Set the ElevenLabs voice ID for "$_voice" in Settings.');
      return;
    }
    final text = (widget.script.narration?.trim().isNotEmpty ?? false)
        ? widget.script.narration!.trim()
        : widget.script.scenes
            .map((s) => s.narration)
            .where((t) => t.trim().isNotEmpty)
            .join(' ');
    if (text.trim().isEmpty) {
      _toast('No narration text to synthesize.');
      return;
    }
    setState(() => _busy = true);
    try {
      final dir = await ref.read(locationsProvider).scripts();
      final file = await ref.read(elevenLabsTtsProvider).synthesizeToFile(
        apiKey: key,
        voiceId: voiceId,
        text: text,
        dir: dir,
        format: fmt.toLowerCase(),
        fileName: '${widget.script.title}_$_voice',
      );
      _toast('Saved ${file.path}');
    } catch (e) {
      _toast('TTS failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PsGlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_tree_outlined,
                size: 18,
                color: AppColors.violetBright,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AI Recap outputs',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Study → Subtitles → Myanmar translate → TTS. AI steps use your '
            'configured API key.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PsCompactTool(
                icon: Icons.download_rounded,
                label: 'Download SRT',
                onPressed: _busy ? null : () => _save(translate: false),
              ),
              PsCompactTool(
                icon: Icons.translate_rounded,
                label: _busy ? 'Translating…' : 'Translate → Myanmar',
                onPressed: _busy ? null : () => _save(translate: true),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'TTS — Myanmar voices',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final v in _voices)
                ChoiceChip(
                  label: Text(v),
                  selected: _voice == v,
                  onSelected: (_) => setState(() => _voice = v),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PsCompactTool(
                icon: Icons.audiotrack_rounded,
                label: 'Download WAV',
                onPressed: () => _tts('WAV'),
              ),
              PsCompactTool(
                icon: Icons.audiotrack_rounded,
                label: 'Download MP3',
                onPressed: () => _tts('MP3'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Configure your ElevenLabs key + voice IDs in Settings → '
            'Text-to-Speech. Download saves an MP3/WAV into the app scripts '
            'folder.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
