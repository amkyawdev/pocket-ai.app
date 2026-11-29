import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/media/subtitle-engine/srt_parser.dart';
import 'package:pocket_studio/feature/subtitles/hf/hf_translation_controller.dart';
import 'package:pocket_studio/feature/subtitles/hf/hf_tts_controller.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';

/// Hugging Face provider screens (Translate + TTS) reached through the
/// backend proxy. There is deliberately NO client-side token field: the worker
/// holds `HF_TOKEN` as a secret.
class HfScreen extends ConsumerStatefulWidget {
  const HfScreen({super.key});

  @override
  ConsumerState<HfScreen> createState() => _HfScreenState();
}

class _HfScreenState extends ConsumerState<HfScreen> {
  int _tab = 0;
  SubtitleDocument? _sourceDoc;
  List<String> _paragraphs = const [];
  bool _pickedSrt = false;

  final TextEditingController _ttsText = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(hfTranslationControllerProvider.notifier).init();
        ref.read(hfTtsControllerProvider.notifier).init();
      }
    });
  }

  @override
  void dispose() {
    _ttsText.dispose();
    super.dispose();
  }

  Future<void> _pickSource() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['srt', 'txt', 'vtt'],
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || !mounted) return;
    try {
      final content = await File(path).readAsString();
      final lower = path.toLowerCase();
      if (lower.endsWith('.srt') || lower.endsWith('.vtt')) {
        final doc = SrtParser.parse(content, sourcePath: path);
        setState(() {
          _sourceDoc = doc;
          _paragraphs = const [];
          _pickedSrt = true;
        });
      } else {
        setState(() {
          _paragraphs = (content
                  .split(RegExp(r'\n\s*\n'))
                  .map((p) => p.trim())
                  .where((p) => p.isNotEmpty)
                  .toList());
          _sourceDoc = null;
          _pickedSrt = false;
        });
      }
    } catch (e) {
      _snack('Could not read the source file: $e');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final tState = ref.watch(hfTranslationControllerProvider);
    final ttState = ref.watch(hfTtsControllerProvider);
    final tCtrl = ref.read(hfTranslationControllerProvider.notifier);
    final ttCtrl = ref.read(hfTtsControllerProvider.notifier);

    final backend = tState.backendStatus ?? ttState.backendStatus;
    final backendChecked = tState.backendChecked || ttState.backendChecked;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _Header(onBack: () => context.go(GoRoutes.dashboard)),
        const SizedBox(height: 12),
        _BackendCard(status: backend, checked: backendChecked),
        const SizedBox(height: 12),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Translate'), icon: Icon(Icons.translate_rounded)),
            ButtonSegment(value: 1, label: Text('Text to speech'), icon: Icon(Icons.record_voice_over_rounded)),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: 14),
        if (_tab == 0)
          _translateTab(tState, tCtrl)
        else
          _ttsTab(ttState, ttCtrl),
        const SizedBox(height: 8),
        const Text(
          'Free tier/credits: Hugging Face free access depends on the account, '
          'plan and per-model quotas, and can change. Nothing here is '
          'guaranteed free or unlimited.',
          style: TextStyle(fontSize: 11, color: Colors.white54, height: 1.4),
        ),
      ],
    );
  }

  // ---- Translate tab ------------------------------------------------------
  Widget _translateTab(HfTranslationState state, HfTranslationController ctrl) {
    final models = HfModelRegistry.restrictedTo(
      HfTask.translation,
      state.backendStatus?.allowedModels ?? const [],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsGlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('Model'),
              DropdownButtonFormField<String>(
                initialValue: state.modelId,
                items: [
                  for (final m in models)
                    DropdownMenuItem(value: m.id, child: Text(m.id)),
                ],
                onChanged: state.translating ? null : (v) => v != null ? ctrl.setModel(v) : null,
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _langDropdown(
                      label: 'Source',
                      value: state.sourceLang,
                      enabled: !state.translating,
                      onChanged: (v) => ctrl.setLanguages(source: v, target: state.targetLang),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _langDropdown(
                      label: 'Target',
                      value: state.targetLang,
                      enabled: !state.translating,
                      onChanged: (v) => ctrl.setLanguages(source: state.sourceLang, target: v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (state.licenseWarning != null) ...[
          const SizedBox(height: 10),
          _WarningCard(text: state.licenseWarning!),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 10),
          _NoticeCard(text: state.error!, color: AppColors.danger),
        ],
        const SizedBox(height: 10),
        PsGlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _sourceDesc,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 10),
              if (!state.translating) ...[
                CompactActionButton(
                  icon: Icons.folder_open_rounded,
                  label: 'Pick SRT or TXT',
                  onPressed: _pickSource,
                ),
                const SizedBox(height: 10),
                PsButton.primary(
                  label: 'Translate',
                  icon: Icons.translate_rounded,
                  onPressed: _canTranslate ? _startTranslate : null,
                ),
              ] else ...[
                LinearProgressIndicator(value: state.progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 8),
                Text(
                  'Chunk ${state.completed}/${state.total}',
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                const SizedBox(height: 10),
                PsButton.primary(label: 'Cancel', icon: Icons.stop_rounded, onPressed: ctrl.cancel),
              ],
            ],
          ),
        ),
        if (state.phase == HfTranslationPhase.done) ...[
          const SizedBox(height: 10),
          PsGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Translated', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                if (_pickedSrt && state.translatedDoc != null)
                  Text('${state.translatedDoc!.cues.length} cues · timestamps and ids preserved.', style: const TextStyle(fontSize: 12.5)),
                if (state.outputPath != null) ...[
                  const SizedBox(height: 6),
                  Text(state.outputPath!, style: const TextStyle(fontSize: 12, color: AppColors.electricBlueBright), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  CompactActionButton(
                    icon: Icons.copy_rounded,
                    label: 'Copy path',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: state.outputPath!));
                      _snack('Output path copied.');
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  bool get _canTranslate =>
      _pickedSrt ? _sourceDoc != null : _paragraphs.isNotEmpty;

  Future<void> _startTranslate() async {
    final ok = _pickedSrt
        ? await ref
              .read(hfTranslationControllerProvider.notifier)
              .translateSrt(_sourceDoc!)
        : await ref
              .read(hfTranslationControllerProvider.notifier)
              .translateTxt(_paragraphs);
    if (!ok && mounted) {
      final e = ref.read(hfTranslationControllerProvider).error;
      if (e != null) _snack(e.length > 160 ? '${e.substring(0, 160)}…' : e);
    }
  }

  String get _sourceDesc {
    if (_pickedSrt) {
      final cues = _sourceDoc?.cues.length ?? 0;
      return 'Source: SRT · $cues cues';
    }
    return _paragraphs.isEmpty ? 'Source: none — pick a file' : 'Source: TXT · ${_paragraphs.length} paragraphs';
  }

  // ---- TTS tab ------------------------------------------------------------
  Widget _ttsTab(HfTtsState state, HfTtsController ctrl) {
    final models = HfModelRegistry.restrictedTo(
      HfTask.textToSpeech,
      state.backendStatus?.allowedModels ?? const [],
    );
    final selected = HfModelRegistry.byId(state.modelId ?? '');
    final langOptions = (selected?.supportedTargetLanguages ?? const []).map((l) => l.iso6391).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsGlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('Model'),
              DropdownButtonFormField<String>(
                initialValue: state.modelId,
                items: [
                  for (final m in models)
                    DropdownMenuItem(value: m.id, child: Text(m.id)),
                ],
                onChanged: state.synthesizing ? null : (v) => v != null ? ctrl.setModel(v) : null,
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (selected != null && langOptions.isNotEmpty) ...[
                _label('Language'),
                DropdownButtonFormField<String>(
                  initialValue: (langOptions.contains(state.language)) ? state.language : langOptions.first,
                  items: [
                    for (final l in langOptions)
                      DropdownMenuItem(
                        value: l,
                        child: Text(HfLanguageCodes.resolve(l)?.name ?? l),
                      ),
                  ],
                  onChanged: state.synthesizing ? null : (v) => v != null ? ctrl.setLanguage(v) : null,
                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                ),
              ] else ...[
                const Text('No language options for this model yet.', style: TextStyle(fontSize: 12)),
              ],
              if (selected?.supportsSpeed == true) ...[
                const SizedBox(height: 12),
                _label('Speed'),
                Slider(
                  value: state.speed,
                  min: 0.5,
                  max: 2,
                  onChanged: state.synthesizing ? null : ctrl.setSpeed,
                ),
              ],
              if (selected != null && !selected.supportsSpeed)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Speed/voice control is not supported by this model.',
                    style: TextStyle(fontSize: 11.5, color: Colors.white54),
                  ),
                ),
            ],
          ),
        ),
        if (state.licenseWarning != null) ...[
          const SizedBox(height: 10),
          _WarningCard(text: state.licenseWarning!),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 10),
          _NoticeCard(text: state.error!, color: AppColors.danger),
        ],
        const SizedBox(height: 10),
        PsGlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label('Text to speak'),
              TextField(
                controller: _ttsText,
                enabled: !state.synthesizing,
                maxLines: 5,
                minLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Enter Burmese/English text…',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              if (!state.synthesizing)
                PsButton.primary(
                  label: 'Synthesize',
                  icon: Icons.graphic_eq_rounded,
                  onPressed: _ttsText.text.trim().isEmpty
                      ? null
                      : () async {
                          final ok = await ref
                              .read(hfTtsControllerProvider.notifier)
                              .synthesize(_ttsText.text);
                          if (!ok && mounted) {
                            final e = ref.read(hfTtsControllerProvider).error;
                            if (e != null) _snack(e);
                          }
                        },
                )
              else ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 10),
                PsButton.primary(label: 'Cancel', icon: Icons.stop_rounded, onPressed: ctrl.cancel),
              ],
            ],
          ),
        ),
        if (state.phase == HfTtsPhase.done && state.outputPath != null) ...[
          const SizedBox(height: 10),
          TtsOutputCard(path: state.outputPath!, mime: state.audioMime ?? ''),
        ],
      ],
    );
  }

  Widget _langDropdown({
    required String label,
    required String value,
    required bool enabled,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        DropdownButtonFormField<String>(
          initialValue: value,
          items: [
            for (final l in HfLanguageCodes.known)
              DropdownMenuItem(value: l.iso6391, child: Text(l.name)),
          ],
          onChanged: enabled ? (v) => v != null ? onChanged(v) : null : null,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: onBack),
        Expanded(
          child: Text('Hugging Face provider', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        ),
        const Icon(Icons.hub_outlined, color: AppColors.violetBright),
      ],
    );
  }
}

class _BackendCard extends StatelessWidget {
  const _BackendCard({required this.status, required this.checked});
  final HfBackendStatus? status;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final configured = status?.configured ?? false;
    final color = !checked
        ? AppColors.amber
        : configured
        ? AppColors.aqua
        : AppColors.danger;
    return PsGlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 18, color: color),
              const SizedBox(width: 8),
              Text('Provider backend', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(
                !checked
                    ? 'checking…'
                    : configured
                    ? 'configured'
                    : 'not configured',
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            !checked
                ? 'Contacting the worker…'
                : configured
                ? 'The worker holds HF_TOKEN as a secret. No token is stored on this device.'
                : 'The worker has no HF_TOKEN secret yet — see docs/huggingface_providers.md to set it.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
          ),
          if (status != null && status!.allowedModels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Allowlisted: ${status!.allowedModels.join(', ')}',
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return _NoticeCard(text: text, color: AppColors.amber);
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

class TtsOutputCard extends StatefulWidget {
  const TtsOutputCard({super.key, required this.path, required this.mime});
  final String path;
  final String mime;

  @override
  State<TtsOutputCard> createState() => _TtsOutputCardState();
}

class _TtsOutputCardState extends State<TtsOutputCard> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    // video_player plays audio-only files on Android via ExoPlayer. If it
    // cannot, the card still shows the saved path and a copy action.
    final controller = VideoPlayerController.file(File(widget.path));
    controller.initialize().then((_) {
      if (mounted) {
        setState(() {
          _controller = controller;
        });
      }
    }).catchError((_) {
      controller.dispose();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Audio generated', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(widget.path, style: const TextStyle(fontSize: 12, color: AppColors.electricBlueBright), maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PsButton.secondary(
                  label: 'Play',
                  icon: _controller?.value.isPlaying == true ? Icons.stop_circle_rounded : Icons.play_arrow_rounded,
                  onPressed: () {
                    final c = _controller;
                    if (c == null) return;
                    if (c.value.isPlaying) {
                      c.pause();
                    } else {
                      c.play();
                    }
                    setState(() {});
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CompactActionButton(
                  icon: Icons.copy_rounded,
                  label: 'Copy path',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.path));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Audio path copied.')),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}