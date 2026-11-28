import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/models/project.dart';
import '../../services/render/experimental_media3_bridge.dart';
import '../../shared/models/movie_recap.dart';
import '../../shared/models/render.dart';
import '../../shared/widgets/compact_action_button.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/ps_button.dart';
import 'render_controller.dart';

class RenderScreen extends ConsumerStatefulWidget {
  const RenderScreen({super.key, this.editorProject});
  final MovieRecapProject? editorProject;

  @override
  ConsumerState<RenderScreen> createState() => _RenderScreenState();
}

class _RenderScreenState extends ConsumerState<RenderScreen> {
  bool _media3Busy = false;
  static const _enableMedia3 = bool.fromEnvironment('EXPERIMENTAL_MEDIA3');
  @override
  void initState() {
    super.initState();
    final project = widget.editorProject;
    if (project != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(renderControllerProvider.notifier).setEditorProject(project);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(renderControllerProvider);
    final projects = widget.editorProject == null
        ? ref.watch(projectsProvider)
        : AsyncValue<List<Project>>.data(state.projects);
    final controller = ref.read(renderControllerProvider.notifier);

    projects.whenData((list) {
      if (widget.editorProject == null && !identical(list, state.projects)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) controller.setProjects(list);
        });
      }
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const DemoBanner(
          text:
              'FFmpeg export requires a valid local source video and a supported '
              'device. Editor subtitle files and watermark are not included in '
              'this render flow. Supported effects and trim are passed for '
              'the current editor project.',
        ),
        const SizedBox(height: 14),
        if (projects.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (projects.hasError)
          ErrorState(
            message: 'Could not load projects: ${projects.error}',
            onRetry: () => ref.invalidate(projectsProvider),
          )
        else if (widget.editorProject != null)
          GlowCard(child: Text('Editor project: ${widget.editorProject!.title}'))
        else
        _ProjectSelector(
          projects: state.projects,
          selected: state.selectedProject,
          onChanged: _media3Busy ? null : controller.selectProject,
          onNew: () => context.go(GoRoutes.recap),
        ),
        if (!projects.isLoading && !projects.hasError && state.selectedProject == null) ...[
          const SizedBox(height: 16),
          EmptyState(
            icon: Icons.movie_filter_outlined,
            title: 'No project to render',
            message: 'Generate a recap first so the renderer has a source to export.',
            actionLabel: 'Go to Generate Recap',
            onAction: () => context.go(GoRoutes.recap),
          ),
        ] else if (!projects.isLoading && !projects.hasError && state.selectedProject != null) ...[
          const SizedBox(height: 16),
          _PresetPanel(
            preset: state.preset,
            onChanged: controller.updatePreset,
          ),
          const SizedBox(height: 14),
          _PreviewPane(preset: state.preset),
          const SizedBox(height: 8),
          _ProgressCard(state: state, media3Busy: _media3Busy),
          if (_enableMedia3 && Platform.isAndroid) ...[
            const SizedBox(height: 14),
            _Media3Experiment(
              key: ValueKey(state.selectedProject!.id),
              project: state.selectedProject!,
              editorProject: widget.editorProject,
              ffmpegBusy: state.busy,
              onBusy: (busy) { if (mounted) setState(() => _media3Busy = busy); },
            ),
          ],
          const SizedBox(height: 14),
          _CommandPreview(command: controller.previewCommand),
        ],
      ],
    );
  }
}

class _ProjectSelector extends StatelessWidget {
  const _ProjectSelector({
    required this.projects,
    required this.selected,
    required this.onChanged,
    required this.onNew,
  });

  final List<Project> projects;
  final Project? selected;
  final ValueChanged<Project?>? onChanged;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.video_library_outlined, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<Project>(
                isExpanded: true,
                hint: const Text('Select a recap project'),
                value: selected,
                items: [
                  for (final p in projects)
                    DropdownMenuItem(
                      value: p,
                      child: Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: onChanged,
              ),
            ),
          ),
          if (projects.isEmpty)
            TextButton(onPressed: onNew, child: const Text('New recap')),
        ],
      ),
    );
  }
}

class _PresetPanel extends StatelessWidget {
  const _PresetPanel({required this.preset, required this.onChanged});

  final RenderPreset preset;
  final ValueChanged<RenderPreset> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Output settings',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          _Label('Aspect ratio'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final ratio in Ratios.all)
                ChoiceChip(
                  label: Text(ratio),
                  selected: preset.ratio == ratio,
                  onSelected: (_) => onChanged(preset.copyWith(ratio: ratio)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _Label('Quality / resolution'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final quality in const ['720p', '1080p', '4K'])
                ChoiceChip(
                  label: Text('$quality · ${_resLabel(preset, quality)}'),
                  selected: preset.quality == quality,
                  onSelected: (_) =>
                      onChanged(preset.copyWith(quality: quality)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _Label('Frame rate'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final fps in const [24, 30, 60])
                ChoiceChip(
                  label: Text('$fps fps'),
                  selected: preset.fps == fps,
                  onSelected: (_) => onChanged(preset.copyWith(fps: fps)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _Label('Subtitle style (not applied by this renderer)'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final style in const ['flat', 'bordered', 'background'])
                ChoiceChip(
                  label: Text(style),
                  selected: preset.subtitleStyle == style,
                  onSelected: null,
                ),
            ],
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Logo watermark (not available)'),
            value: false,
            onChanged: null,
          ),
          const SizedBox(height: 4),
          _Label('Playback speed'),
          Row(
            children: [
              Expanded(
                child: Slider(
                  min: 0.5,
                  max: 2.0,
                  divisions: 6,
                  value: preset.speed,
                  label: '${preset.speed}×',
                  onChanged: (v) => onChanged(preset.copyWith(speed: v)),
                ),
              ),
              Text(
                '${preset.speed}×',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _resLabel(RenderPreset preset, String quality) {
    final d = Ratios.dimensions(preset.ratio, quality);
    return '${d.width}×${d.height}';
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontWeight: FontWeight.w700),
  );
}

class _PreviewPane extends StatelessWidget {
  const _PreviewPane({required this.preset});
  final RenderPreset preset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = preset.dimensions;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xFF05050A),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 96,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.violet, AppColors.magenta],
              ),
            ),
            child: const Icon(
              Icons.tune_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preset preview (not video)\n${preset.ratio} • ${d.width}×${d.height} • ${preset.fps}fps',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${preset.quality} • ${preset.speed}× • subtitle / watermark unavailable',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends ConsumerWidget {
  const _ProgressCard({required this.state, required this.media3Busy});
  final RenderState state;
  final bool media3Busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(renderControllerProvider.notifier);

    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _phaseTitle(state.phase),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (state.busy) ...[
            LinearProgressIndicator(
              value: state.progress,
              minHeight: 7,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 6),
            Text(
              '${(state.progress * 100).round()}%',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
          if (state.log.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: const Color(0xFF0A0A12),
              ),
              child: Text(
                state.log,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Colors.white70,
                  height: 1.4,
                ),
              ),
            ),
          ],
          if (state.phase == RenderPhase.done && state.outputPath != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  color: AppColors.aqua,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'FFmpeg reported success. Output: ${state.outputPath}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.aqua,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (state.error != null) ...[
            const SizedBox(height: 10),
            Text(
              state.error!,
              style: const TextStyle(color: AppColors.danger, fontSize: 13),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (state.phase == RenderPhase.running)
                CompactActionButton(
                  icon: Icons.stop_rounded,
                  label: 'Cancel',
                  danger: true,
                  onPressed: controller.cancel,
                )
              else if (state.phase == RenderPhase.error ||
                  state.phase == RenderPhase.cancelled)
                CompactActionButton(
                  icon: Icons.refresh_rounded,
                  label: 'Retry',
                  active: true,
                  onPressed: controller.retry,
                )
              else
                PsButton.primary(
                  label: state.phase == RenderPhase.done
                      ? 'Render again'
                      : 'Start render',
                  icon: Icons.movie_filter_outlined,
                  expand: false,
                  onPressed: state.selectedProject == null || media3Busy
                      ? null
                      : () async {
                          await controller.start();
                          ref.invalidate(projectsProvider);
                        },
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _phaseTitle(RenderPhase phase) => switch (phase) {
    RenderPhase.running => 'Rendering…',
    RenderPhase.done => 'Render complete',
    RenderPhase.cancelled => 'Render cancelled',
    RenderPhase.error => 'Render failed',
    RenderPhase.idle => 'Ready to render',
  };
}

class _CommandPreview extends StatelessWidget {
  const _CommandPreview({required this.command});
  final String command;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (command.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Illustrative FFmpeg command (actual settings may differ)',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: const Color(0xFF0A0A12),
          ),
          child: Text(
            command,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 10.5,
              color: Colors.white60,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}


/// Opt-in development-only Media3 flow. Preserves original geometry and speed;
/// it does not claim to apply the FFmpeg preset, effects, or subtitle overlays.
class _Media3Experiment extends ConsumerStatefulWidget {
  const _Media3Experiment({
    super.key, required this.project, required this.editorProject,
    required this.ffmpegBusy, required this.onBusy,
  });
  final Project project;
  final MovieRecapProject? editorProject;
  final bool ffmpegBusy;
  final ValueChanged<bool> onBusy;

  @override
  ConsumerState<_Media3Experiment> createState() => _Media3ExperimentState();
}

class _Media3ExperimentState extends ConsumerState<_Media3Experiment> {
  final _bridge = ExperimentalMedia3Bridge();
  StreamSubscription<Map<String, dynamic>>? _subscription;
  bool _running = false;
  bool _cancelRequested = false;
  double? _progress;
  String? _message;

  Future<void> _start() async {
    final source = widget.project.source;
    if (source == null || source.isEmpty || _running || widget.ffmpegBusy) return;
    setState(() { _running = true; _progress = null; _message = null; });
    _cancelRequested = false;
    widget.onBusy(true);
    try {
      _subscription = _bridge.events.listen((event) {
        if (!mounted) return;
        final status = event['status'];
        if (status == 'running') {
          final percent = event['progress'];
          if (percent is num) setState(() => _progress = (percent / 100).clamp(0.0, 1.0));
        } else if (status == 'done' || status == 'error' || status == 'cancelled') {
          setState(() {
            _running = false;
            _message = status == 'done'
                ? 'Media3 reported success: ${event['output']}'
                : status == 'error'
                    ? 'Media3 error: ${event['message']}'
                    : 'Media3 export cancelled.';
          });
          widget.onBusy(false);
          _subscription?.cancel();
          _subscription = null;
        }
      }, onError: (Object error) {
        _cancelRequested = true;
        _bridge.cancel().catchError((_) {});
        if (!mounted) return;
        setState(() { _running = false; _message = 'Media3 event error: $error'; });
        widget.onBusy(false);
      });
      await _bridge.waitUntilReady();
      if (!mounted || _cancelRequested) return;
      final directory = await ref.read(locationsProvider).renderOutput();
      if (!mounted || _cancelRequested) return;
      final output = '${directory.path}/media3_${DateTime.now().microsecondsSinceEpoch}.mp4';
      await _bridge.start(
        input: source,
        output: output,
        startMs: widget.editorProject?.trimStartMs ?? 0,
        endMs: widget.editorProject?.trimEndMs ?? 0,
      );
      if (_cancelRequested || !mounted) await _bridge.cancel();
    } catch (error) {
      await _subscription?.cancel();
      _subscription = null;
      if (!mounted) return;
      setState(() { _running = false; _message = 'Media3 could not start: $error'; });
      widget.onBusy(false);
    }
  }

  Future<void> _cancel() async {
    _cancelRequested = true;
    try {
      await _bridge.cancel();
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not cancel Media3: $error');
    } finally {
      await _subscription?.cancel();
      _subscription = null;
      if (mounted) {
        setState(() => _running = false);
        widget.onBusy(false);
      }
    }
  }

  @override
  void dispose() {
    _cancelRequested = true;
    if (_running) _bridge.cancel().catchError((_) {});
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final edited = widget.editorProject;
    final unsupported = edited != null && (edited.effects.isNotEmpty || edited.speed != 1.0);
    final noVideo = widget.project.source == null || widget.project.sourceType != 'video';
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Experimental Media3 export', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text('Android only. Uses the original video geometry and frame rate with optional trim. '
              'The output settings above, speed, effects, subtitles and watermark are not applied. '
              'No automatic FFmpeg fallback. This has not been device-tested.'),
          if (unsupported) const Text('Remove effects and reset speed to 1× before trying Media3.'),
          if (_message != null) Padding(
            padding: const EdgeInsets.only(top: 8), child: Text(_message!),
          ),
          if (_running) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _progress),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _running ? _cancel : (widget.ffmpegBusy || unsupported || noVideo ? null : _start),
            icon: Icon(_running ? Icons.stop_rounded : Icons.science_outlined),
            label: Text(_running ? 'Cancel Media3' : 'Try Media3 (experimental)'),
          ),
        ],
      ),
    );
  }
}
