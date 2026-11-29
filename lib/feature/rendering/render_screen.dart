import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/domain/project/project.dart';
import 'package:pocket_studio/domain/export/render.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/placeholder_thumbnail.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/feature/rendering/render_controller.dart';

enum _OutputKind { video, subtitles, voiceover, all }

extension _OutputKindLabel on _OutputKind {
  String get label => switch (this) {
    _OutputKind.video => 'Video (.mp4)',
    _OutputKind.subtitles => 'Subtitles (.srt)',
    _OutputKind.voiceover => 'Voiceover audio',
    _OutputKind.all => 'All assets',
  };
}

/// Render & Export — mobile-first export studio wrapped around the real
/// FFmpeg renderer. Keeps an honest idle/running/done/error/cancelled state.
class RenderScreen extends ConsumerStatefulWidget {
  const RenderScreen({super.key, this.editorProject});

  final MovieRecapProject? editorProject;

  @override
  ConsumerState<RenderScreen> createState() => _RenderScreenState();
}

class _RenderScreenState extends ConsumerState<RenderScreen> {
  _OutputKind _outputType = _OutputKind.video;
  double _voiceVolume = 0.8;
  double _bgmVolume = 0.5;
  bool _logOpen = false;

  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  VideoPlayerController? _outPreview;
  String? _assetOutputPath;

  @override
  void initState() {
    super.initState();
    final project = widget.editorProject;
    if (project != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(renderControllerProvider.notifier)
              .setEditorProject(project);
        }
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _watch.stop();
    _outPreview?.dispose();
    super.dispose();
  }

  String _fmt(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  String _srt(int ms) {
    final h = (ms ~/ 3600000).toString().padLeft(2, '0');
    final m = ((ms ~/ 60000) % 60).toString().padLeft(2, '0');
    final s = ((ms ~/ 1000) % 60).toString().padLeft(2, '0');
    final milli = (ms % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$milli';
  }

  String _safeName(String title) =>
      title.trim().isEmpty
          ? 'untitled'
          : title.replaceAll(RegExp(r'[^\w]+'), '_');

  void _startWatch() {
    _watch
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _stopWatch() {
    _ticker?.cancel();
    _watch.stop();
  }

  Future<void> _startRender(RenderController controller) async {
    setState(() => _assetOutputPath = null);
    _startWatch();
    if (_outputType == _OutputKind.subtitles) {
      final path = await _exportSrt();
      _stopWatch();
      if (mounted) {
        setState(() => _assetOutputPath = path);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              path == null
                  ? 'No subtitles to export. Add a script or a subtitle file.'
                  : 'Subtitles exported to $path',
            ),
          ),
        );
      }
      return;
    }
    if (_outputType == _OutputKind.voiceover) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voiceover export needs a configured TTS provider.'),
        ),
      );
      return;
    }
    await controller.start();
  }

  Future<String?> _exportSrt() async {
    final locations = ref.read(locationsProvider);
    final dir = await locations.renderOutput();
    final buffer = StringBuffer();
    final project = widget.editorProject;
    var index = 1;
    var found = false;
    final scenes = project?.script?.scenes;
    if (scenes != null) {
      for (final scene in scenes) {
        final text = scene.subtitle.isNotEmpty
            ? scene.subtitle
            : scene.narration;
        if (text.trim().isEmpty) continue;
        buffer
          ..writeln(index)
          ..writeln(
            '${_srt(scene.startMs)} --> ${_srt(scene.startMs + scene.durationMs)}',
          )
          ..writeln(text)
          ..writeln();
        index++;
        found = true;
      }
    }
    if (!found) {
      final doc = ref.read(subtitlesControllerProvider).doc;
      if (doc != null) {
        for (final cue in doc.cues) {
          buffer
            ..writeln(index)
            ..writeln('${_srt(cue.startMs)} --> ${_srt(cue.endMs)}')
            ..writeln(cue.text)
            ..writeln();
          index++;
          found = true;
        }
      }
    }
    if (!found) return null;
    final title = project?.title ??
        ref.read(renderControllerProvider).selectedProject?.title ??
        'recap';
    final file = File('${dir.path}/${_safeName(title)}_subtitles.srt');
    await file.writeAsString(buffer.toString());
    return file.path;
  }

  Future<void> _previewOutput(String path) async {
    _outPreview?.dispose();
    _outPreview = null;
    try {
      final controller = VideoPlayerController.file(File(path));
      await controller.initialize();
      if (mounted) {
        setState(() => _outPreview = controller);
      } else {
        controller.dispose();
      }
    } catch (_) {
      // Not a playable video; the output card still shows its metadata.
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(renderControllerProvider);
    final controller = ref.read(renderControllerProvider.notifier);

    ref.listen<RenderState>(renderControllerProvider, (prev, next) {
      if (next.phase != RenderPhase.running && prev?.phase == RenderPhase.running) {
        _stopWatch();
      }
      if (next.phase == RenderPhase.done) {
        final path = next.outputPath;
        if (path != null) _previewOutput(path);
        if (_outputType == _OutputKind.all) {
          _exportSrt().then((p) {
            if (mounted && p != null) {
              setState(() => _assetOutputPath = p);
            }
          });
        }
      }
    });

    final project = state.selectedProject;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _RenderHeader(
          projectTitle:
              widget.editorProject?.title ?? project?.title ?? 'No project',
          engine: 'FFmpeg (libx264)',
          mode: state.phase,
          onBack: () => context.go(GoRoutes.editor),
        ),
        const SizedBox(height: 14),
        if (project == null)
          _NoProjectCard(onNew: () => context.go(GoRoutes.recap))
        else ...[
          _ProjectSummary(project: project, preset: state.preset),
          const SizedBox(height: 14),
          _OutputSettings(
            preset: state.preset,
            outputType: _outputType,
            subtitleBurnIn: state.preset.subtitleBurnIn,
            voiceVolume: _voiceVolume,
            bgmVolume: _bgmVolume,
            onOutputType: (t) => setState(() => _outputType = t),
            onPresetChanged: controller.updatePreset,
            onSubtitleMode: (b) =>
                controller.updatePreset(state.preset.copyWith(subtitleBurnIn: b)),
            onVoiceVolume: (v) => setState(() => _voiceVolume = v),
            onBgmVolume: (v) => setState(() => _bgmVolume = v),
          ),
          const SizedBox(height: 16),
          _ExecuteCard(
            state: state,
            outputType: _outputType,
            elapsed: _fmt(_watch.elapsed.inSeconds),
            estimated: _estimated(state),
            logOpen: _logOpen,
            assetOutputPath: _assetOutputPath,
            onToggleLog: () => setState(() => _logOpen = !_logOpen),
            onStart: () => _startRender(controller),
            onCancel: () => controller.cancel(),
            onRetry: () => controller.retry(),
          ),
          if (state.phase == RenderPhase.done || _assetOutputPath != null)
            ..._outputCards(state),
        ],
      ],
    );
  }


  String? _estimated(RenderState s) {
    if (s.progress <= 0.02) return null;
    final elapsed = _watch.elapsedMilliseconds;
    final total = elapsed / s.progress;
    final remaining = (total - elapsed) ~/ 1000;
    return _fmt(remaining);
  }

  List<Widget> _outputCards(RenderState s) {
    final videoPath = s.outputPath;
    final srtPath = _assetOutputPath;
    final files = <String, String>{
      if (videoPath != null) 'MP4 video': videoPath,
      if (srtPath != null) 'SRT subtitles': srtPath,
    };
    final widget = _CompletedCard(
      files: files,
      preview: _outPreview,
      onDownload: () => _copyPath(files.values.first),
      onShare: () => _copyPath(files.values.first),
      onBackToEditor: () => context.go(GoRoutes.editor),
      onAnother: () => context.go(GoRoutes.recap),
    );
    return [const SizedBox(height: 16), widget];
  }

  void _copyPath(String path) {
    Clipboard.setData(ClipboardData(text: path));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Output path copied: $path')),
    );
  }
}

// ===========================================================================
//  Header & project summary
// ===========================================================================
class _RenderHeader extends StatelessWidget {
  const _RenderHeader({
    required this.projectTitle,
    required this.engine,
    required this.mode,
    required this.onBack,
  });

  final String projectTitle;
  final String engine;
  final RenderPhase mode;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (badge, color) = switch (mode) {
      RenderPhase.running => ('Rendering', AppColors.violetBright),
      RenderPhase.done => ('Completed', AppColors.aqua),
      RenderPhase.error => ('Error', AppColors.danger),
      RenderPhase.cancelled => ('Cancelled', AppColors.amber),
      _ => ('Idle', AppColors.electricBlueBright),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back to editor',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: onBack,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Render & Export',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    projectTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Engine: $engine',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

class _NoProjectCard extends StatelessWidget {
  const _NoProjectCard({required this.onNew});

  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Icon(Icons.movie_filter_outlined, size: 34),
          const SizedBox(height: 10),
          Text(
            'No project to render',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Open a recap from the studio or generate a new one first.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          PsButton.primary(
            label: 'Go to Auto Recap',
            icon: Icons.auto_awesome_rounded,
            expand: false,
            onPressed: onNew,
          ),
        ],
      ),
    );
  }
}

class _ProjectSummary extends StatelessWidget {
  const _ProjectSummary({required this.project, required this.preset});

  final Project project;
  final RenderPreset preset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = project.durationSec ?? 0;
    final elements = <(IconData, String)>[
      (Icons.videocam_rounded, 'Video'),
      (Icons.record_voice_over_rounded, 'Voiceover'),
      (Icons.subtitles_rounded, 'Subtitles'),
      (Icons.music_note_rounded, 'BGM'),
    ];
    return PsGlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.summarize_outlined, size: 18),
              const SizedBox(width: 8),
              Text(
                'Project summary',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SummaryRow(
            icon: Icons.timer_outlined,
            label: 'Duration',
            value: TimeFormat.clock((duration * 1000).round()),
          ),
          _SummaryRow(
            icon: Icons.aspect_ratio_rounded,
            label: 'Aspect ratio',
            value: preset.ratio,
          ),
          const SizedBox(height: 10),
          Text(
            'Included elements',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final (icon, label) in elements)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 13, color: AppColors.violetBright),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  Output & encoding settings
// ===========================================================================
class _OutputSettings extends StatelessWidget {
  const _OutputSettings({
    required this.preset,
    required this.outputType,
    required this.subtitleBurnIn,
    required this.voiceVolume,
    required this.bgmVolume,
    required this.onOutputType,
    required this.onPresetChanged,
    required this.onSubtitleMode,
    required this.onVoiceVolume,
    required this.onBgmVolume,
  });

  final RenderPreset preset;
  final _OutputKind outputType;
  final bool subtitleBurnIn;
  final double voiceVolume;
  final double bgmVolume;
  final ValueChanged<_OutputKind> onOutputType;
  final ValueChanged<RenderPreset> onPresetChanged;
  final ValueChanged<bool> onSubtitleMode;
  final ValueChanged<double> onVoiceVolume;
  final ValueChanged<double> onBgmVolume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Output & encoding',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Output type',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final kind in _OutputKind.values) ...[
                  ChoiceChip(
                    label: Text(kind.label),
                    selected: outputType == kind,
                    onSelected: (_) => onOutputType(kind),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Video encoding',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          _Label('Resolution'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final quality in const ['720p', '1080p'])
                ChoiceChip(
                  label: Text('$quality · ${_dims(preset, quality)}'),
                  selected: preset.quality == quality,
                  onSelected: (_) =>
                      onPresetChanged(preset.copyWith(quality: quality)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _Label('Frame rate'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final fps in const [30, 60])
                ChoiceChip(
                  label: Text('$fps fps'),
                  selected: preset.fps == fps,
                  onSelected: (_) =>
                      onPresetChanged(preset.copyWith(fps: fps)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _Label('Speed / quality preset'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final (key, name, _) in const [
                ('fast', 'Fast Mobile', 'veryfast encode'),
                ('balanced', 'Balanced', 'medium encode'),
                ('high', 'High Quality', 'slow encode'),
              ])
                ChoiceChip(
                  label: Text(name),
                  selected: preset.encodePreset == key,
                  onSelected: (_) =>
                      onPresetChanged(preset.copyWith(encodePreset: key)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Subtitles & audio',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Burn-in subtitles'),
                  selected: subtitleBurnIn,
                  onSelected: (_) => onSubtitleMode(true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('Separate .srt'),
                  selected: !subtitleBurnIn,
                  onSelected: (_) => onSubtitleMode(false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Burn-in needs a subtitle file at render time; a separate .srt is '
            'always exported alongside the video.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 8),
          _VolumeSlider(
            icon: Icons.record_voice_over_rounded,
            label: 'Voiceover volume',
            value: voiceVolume,
            onChanged: onVoiceVolume,
          ),
          _VolumeSlider(
            icon: Icons.music_note_rounded,
            label: 'BGM volume',
            value: bgmVolume,
            onChanged: onBgmVolume,
          ),
          const SizedBox(height: 6),
          Text(
            'Audio mixing balance is stored for the renderer; the current '
            'FFmpeg flow keeps the source audio volume.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  String _dims(RenderPreset preset, String quality) {
    final d = Ratios.dimensions(preset.ratio, quality);
    return '${d.width}×${d.height}';
  }
}

class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 15, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        const SizedBox(width: 8),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Expanded(
          child: Slider(value: value, onChanged: onChanged),
        ),
        Text(
          '${(value * 100).round()}%',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.electricBlueBright,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w700,
    ),
  );
}

// ===========================================================================
//  Render execution & live progress
// ===========================================================================
class _ExecuteCard extends StatelessWidget {
  const _ExecuteCard({
    required this.state,
    required this.outputType,
    required this.elapsed,
    required this.estimated,
    required this.logOpen,
    required this.assetOutputPath,
    required this.onToggleLog,
    required this.onStart,
    required this.onCancel,
    required this.onRetry,
  });

  final RenderState state;
  final _OutputKind outputType;
  final String elapsed;
  final String? estimated;
  final bool logOpen;
  final String? assetOutputPath;
  final VoidCallback onToggleLog;
  final VoidCallback onStart;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final running = state.phase == RenderPhase.running;
    final done = state.phase == RenderPhase.done || assetOutputPath != null;
    final error = state.phase == RenderPhase.error;
    final cancelled = state.phase == RenderPhase.cancelled;

    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            switch (state.phase) {
              RenderPhase.running => 'Rendering…',
              RenderPhase.done || RenderPhase.cancelled => 'Finalizing…',
              RenderPhase.error => 'Render error',
              _ => outputType == _OutputKind.subtitles
                  ? 'Export subtitles'
                  : 'Ready to render',
            },
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (running || (state.phase == RenderPhase.done && state.progress < 1)) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: state.progress,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  _stage(state.progress),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.electricBlueBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '${(state.progress * 100).round()}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              estimated == null
                  ? 'Elapsed ${elapsed}s'
                  : 'Elapsed ${elapsed}s · ETA ${estimated}s',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: PsButton.primary(
                    label: 'Cancel render',
                    icon: Icons.stop_rounded,
                    onPressed: onCancel,
                  ),
                ),
              ],
            ),
          ] else if (done) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.verified_rounded, color: AppColors.aqua, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    outputType == _OutputKind.subtitles
                        ? 'Subtitles exported successfully.'
                        : 'Render completed successfully.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.aqua,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CompactActionButton(
                    icon: Icons.refresh_rounded,
                    label: 'Render again',
                    onPressed: onRetry,
                  ),
                ),
              ],
            ),
          ] else if (error) ...[
            const SizedBox(height: 10),
            _InlineNote(
              icon: Icons.error_outline_rounded,
              color: AppColors.danger,
              text: state.error ?? 'The render failed. Check the log below.',
            ),
            const SizedBox(height: 10),
            CompactActionButton(
              icon: Icons.refresh_rounded,
              label: 'Retry',
              onPressed: onRetry,
            ),
          ] else if (cancelled) ...[
            const SizedBox(height: 10),
            _InlineNote(
              icon: Icons.stop_circle_outlined,
              color: AppColors.amber,
              text: 'Render was cancelled by you.',
            ),
          ] else ...[
            const SizedBox(height: 12),
            PsButton.primary(
              label: 'Start Render',
              icon: Icons.play_arrow_rounded,
              onPressed: onStart,
            ),
          ],
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            leading: const Icon(Icons.terminal_rounded, size: 18),
            title: Text(
              'Technical log',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            initiallyExpanded: logOpen,
            onExpansionChanged: (_) => onToggleLog(),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: const Color(0xFF0A0A12),
                ),
                child: Text(
                  state.log.isEmpty
                      ? 'No render activity yet.'
                      : state.log,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _stage(double progress) {
    if (progress < 0.15) return 'Preparing media';
    if (progress < 0.45) return 'Processing audio / TTS';
    if (progress < 0.85) return 'Encoding video';
    return 'Finalizing output';
  }
}

class _InlineNote extends StatelessWidget {
  const _InlineNote({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

// ===========================================================================
//  Completed output & download actions
// ===========================================================================
class _CompletedCard extends StatelessWidget {
  const _CompletedCard({
    required this.files,
    required this.preview,
    required this.onDownload,
    required this.onShare,
    required this.onBackToEditor,
    required this.onAnother,
  });

  final Map<String, String> files;
  final VideoPlayerController? preview;
  final VoidCallback onDownload;
  final VoidCallback onShare;
  final VoidCallback onBackToEditor;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.download_done_rounded, color: AppColors.aqua, size: 20),
              const SizedBox(width: 8),
              Text(
                'Output ready',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: preview?.value.isInitialized == true
                  ? VideoPlayer(preview!)
                  : const PlaceholderThumbnail(
                      width: double.infinity,
                      height: double.infinity,
                      seed: 3,
                      label: 'Preview',
                    ),
            ),
          ),
          const SizedBox(height: 12),
          for (final entry in files.entries) ...[
            _FileRow(name: entry.key, path: entry.value),
            if (entry != files.entries.last) const SizedBox(height: 6),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PsButton.primary(
                  label: 'Download',
                  icon: Icons.download_rounded,
                  onPressed: onDownload,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PsButton.secondary(
                  label: 'Share / Save',
                  icon: Icons.share_rounded,
                  onPressed: onShare,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CompactActionButton(
                  icon: Icons.arrow_back_rounded,
                  label: 'Back to Editor',
                  onPressed: onBackToEditor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CompactActionButton(
                  icon: Icons.refresh_rounded,
                  label: 'Another Recap',
                  onPressed: onAnother,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.name, required this.path});

  final String name;
  final String path;

  String get _size {
    try {
      final size = File(path).lengthSync();
      if (size <= 0) return '—';
      if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    } catch (_) {
      return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.insert_drive_file_outlined, size: 16, color: AppColors.violetBright),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          Text(
            _size,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.electricBlueBright,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}