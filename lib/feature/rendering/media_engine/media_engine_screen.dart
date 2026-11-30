import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/feature/history/render_history_repository.dart';
import 'package:pocket_studio/media/transformer/media_engine_handoff.dart';
import 'package:pocket_studio/media/transformer/media_engine_models.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/feature/rendering/media_engine/media_engine_controller.dart';

/// Minimal, usable connector to the native Media3 engine: inspect a video,
/// trim, choose output size, export, show progress/output validation and the
/// durable render-history list. Kept small on purpose — the full editor stays
/// on the existing FFmpeg path.
class MediaEngineScreen extends ConsumerStatefulWidget {
  const MediaEngineScreen({super.key, this.handoff});

  /// Optional prefill from the editor (current clip + previewed subtitle).
  final MediaEngineHandoff? handoff;

  @override
  ConsumerState<MediaEngineScreen> createState() => _MediaEngineScreenState();
}

class _MediaEngineScreenState extends ConsumerState<MediaEngineScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final controller = ref.read(mediaEngineControllerProvider.notifier);
      await controller.init();
      final handoff = widget.handoff;
      if (handoff == null || !mounted) return;
      await controller.selectInput(handoff.inputPath);
      controller.updateBurnInPosition(handoff.subtitlePosition);
      controller.updateBurnInFontSize(handoff.subtitleFontSize);
      final text = handoff.subtitleText;
      if (text != null && text.isNotEmpty) controller.updateBurnInText(text);
    });
  }

  Future<void> _pickVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp4', 'mov', 'm4v', 'mkv', 'webm', '3gp'],
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || !mounted) return;
    await ref.read(mediaEngineControllerProvider.notifier).selectInput(path);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mediaEngineControllerProvider);
    final controller = ref.read(mediaEngineControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _Header(onBack: () => context.go(GoRoutes.dashboard)),
        const SizedBox(height: 12),
        _ExperimentalBanner(enabled: kMediaEngineEnabled),
        const SizedBox(height: 12),
        if (state.capabilities != null)
          _CapabilitiesCard(capabilities: state.capabilities!),
        const SizedBox(height: 12),
        if (state.error != null)
          _InlineNote(text: state.error!, color: AppColors.danger, icon: Icons.error_outline_rounded),
        if (state.mediaInfo == null)
          _PickCard(
            picking: state.phase == MediaEnginePhase.inspecting,
            onPick: _pickVideo,
          )
        else ...[
          _InspectCard(info: state.mediaInfo!),
          if (state.mediaInfo!.durationMs > 0)
            _TrimCard(
              durationMs: state.mediaInfo!.durationMs,
              startMs: state.trimStartMs,
              endMs: state.trimEndMs,
              enabled: !state.exporting,
              onChanged: (s, e) => controller.updateTrim(startMs: s, endMs: e),
            ),
          _ResolutionCard(
            info: state.mediaInfo!,
            width: state.width,
            height: state.height,
            enabled: !state.exporting,
            onSelected: controller.updateOutputSize,
          ),
          _BurnInCard(
            text: state.burnInText,
            position: state.burnInPosition,
            enabled: !state.exporting,
            onText: controller.updateBurnInText,
            onPosition: controller.updateBurnInPosition,
          ),
          const SizedBox(height: 12),
          _ExecuteCard(
            state: state,
            onStart: controller.export,
            onCancel: controller.cancel,
            onRetry: controller.export,
          ),
        ],
        const SizedBox(height: 16),
        _HistorySection(
          entries: state.history,
          loading: state.historyLoading,
          onRefresh: controller.refreshHistory,
        ),
      ],
    );
  }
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
          child: Text(
            'Media Engine (Media3)',
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const Icon(Icons.memory_rounded, color: AppColors.violetBright),
      ],
    );
  }
}

class _ExperimentalBanner extends StatelessWidget {
  const _ExperimentalBanner({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = enabled ? AppColors.aqua : AppColors.amber;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(enabled ? Icons.verified_rounded : Icons.flaky_rounded, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              enabled
                  ? 'Experimental native engine active. Android-only; real codec/export behavior must be verified on a device.'
                  : 'Native engine is off in this build. Rebuild with --dart-define=EXPERIMENTAL_MEDIA3=true to enable it.',
              style: theme.textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _CapabilitiesCard extends StatelessWidget {
  const _CapabilitiesCard({required this.capabilities});
  final MediaEngineCapabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avc = capabilities.avc;
    final maxW = avc?.maxWidth ?? -1;
    final maxH = avc?.maxHeight ?? -1;
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, size: 18),
              const SizedBox(width: 8),
              Text('Device capabilities', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('Media3 ${capabilities.media3Version}', style: theme.textTheme.labelSmall?.copyWith(color: AppColors.electricBlueBright, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          _capRow('H.264 encode', avc == null ? 'unknown' : avc.available ? 'available' : 'missing', avc?.available == true),
          _capRow('AAC encode', capabilities.aac?.available == true ? 'available' : 'missing', capabilities.aac?.available == true),
          _capRow('Video encoders', capabilities.videoEncoders.take(4).join(', '), capabilities.videoEncoders.isNotEmpty),
          _capRow('Max H.264 size', maxW <= 0 ? 'unknown' : '${maxW}x$maxH', maxW > 0),
          _capRow(
            'OpenGL ES',
            capabilities.openglSupported ? 'ES ${capabilities.glesVersion}' : 'unavailable',
            capabilities.openglSupported,
          ),
        ],
      ),
    );
  }

  Widget _capRow(String label, String value, bool ok) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(Icons.circle, size: 8, color: ok ? AppColors.aqua : AppColors.danger),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5))),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _PickCard extends StatelessWidget {
  const _PickCard({required this.picking, required this.onPick});
  final bool picking;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PsGlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Icon(Icons.video_file_outlined, size: 34),
          const SizedBox(height: 10),
          Text('Pick a video to inspect and export', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('The native engine reads SAF/content URIs without assuming a filesystem path.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
          const SizedBox(height: 12),
          PsButton.primary(
            label: picking ? 'Inspecting…' : 'Choose video',
            icon: Icons.folder_open_rounded,
            expand: false,
            onPressed: picking ? null : onPick,
          ),
        ],
      ),
    );
  }
}

class _InspectCard extends StatelessWidget {
  const _InspectCard({required this.info});
  final MediaInfo info;

  String _fmt(int ms) {
    final s = (ms / 1000).toStringAsFixed(1);
    return '${s}s';
  }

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
              const Icon(Icons.info_outline_rounded, size: 18),
              const SizedBox(width: 8),
              Text('Inspected video', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          _row('Duration', info.durationMs > 0 ? _fmt(info.durationMs) : 'unknown'),
          _row('Resolution', info.width > 0 && info.height > 0 ? '${info.width}x${info.height} (rot ${info.rotationDegrees}°)' : 'unknown'),
          _row('Tracks', info.tracks.map((t) => t.mimeType).join(', ')),
          _row('Container', info.container),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 90, child: Text(k, style: const TextStyle(fontSize: 12.5, color: Colors.white54))),
      Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
    ]),
  );
}

class _TrimCard extends StatelessWidget {
  const _TrimCard({
    required this.durationMs,
    required this.startMs,
    required this.endMs,
    required this.enabled,
    required this.onChanged,
  });

  final int durationMs;
  final int startMs;
  final int endMs;
  final bool enabled;
  final void Function(int start, int end) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxSeconds = (durationMs / 1000).clamp(1, 3600).toDouble();
    final effEnd = endMs == 0 ? durationMs : endMs;
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Trim', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          RangeSlider(
            values: RangeValues(
              (startMs / 1000).clamp(0, maxSeconds).toDouble(),
              (effEnd / 1000).clamp(0, maxSeconds).toDouble(),
            ),
            min: 0,
            max: maxSeconds,
            divisions: maxSeconds.round().clamp(1, 600).toInt(),
            labels: RangeLabels(
              '${(startMs / 1000).toStringAsFixed(1)}s',
              '${(effEnd / 1000).toStringAsFixed(1)}s',
            ),
            onChanged: !enabled
                ? null
                : (values) => onChanged(
                    (values.start * 1000).round(),
                    (values.end * 1000).round(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResolutionCard extends StatelessWidget {
  const _ResolutionCard({
    required this.info,
    required this.width,
    required this.height,
    required this.enabled,
    required this.onSelected,
  });

  final MediaInfo info;
  final int width;
  final int height;
  final bool enabled;
  final void Function(int width, int height) onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final presets = _presets(info);
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Output size', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in presets)
                ChoiceChip(
                  label: Text(p.$1),
                  selected: p.$2 == width && p.$3 == height,
                  onSelected: enabled ? (_) => onSelected(p.$2, p.$3) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<(String, int, int)> _presets(MediaInfo info) {
    final w = info.width > 0 ? info.width : 1280;
    final h = info.height > 0 ? info.height : 720;
    final result = <(String, int, int)>[('Original', w.isEven ? w : w + 1, h.isEven ? h : h + 1)];
    for (final max in [720, 1080]) {
      final maxEdge = (w >= h ? w : h);
      if (maxEdge <= 0) continue;
      final ratio = max / maxEdge;
      final nw = (w * ratio).round();
      final nh = (h * ratio).round();
      result.add((
        '${max}p',
        nw.isEven ? nw : nw + 1,
        nh.isEven ? nh : nh + 1,
      ));
    }
    return result;
  }
}

class _BurnInCard extends StatelessWidget {
  const _BurnInCard({
    required this.text,
    required this.position,
    required this.enabled,
    required this.onText,
    required this.onPosition,
  });

  final String text;
  final int position;
  final bool enabled;
  final ValueChanged<String> onText;
  final ValueChanged<int> onPosition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const labels = ['Bottom', 'Center', 'Top'];
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.subtitles_rounded, size: 18),
              const SizedBox(width: 8),
              Text('Burn-in subtitle', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              const Text('Media3 + OpenGL ES', style: TextStyle(fontSize: 10.5, color: AppColors.aqua, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Rendered through the Media3 effect pipeline (OpenGL ES) and encoded into the MP4, not just a preview overlay.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: text,
            enabled: enabled,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'Optional subtitle text to burn into the video',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: onText,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < labels.length; i++)
                ChoiceChip(
                  label: Text(labels[i]),
                  selected: position == i,
                  onSelected: enabled ? (_) => onPosition(i) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExecuteCard extends StatelessWidget {
  const _ExecuteCard({required this.state, required this.onStart, required this.onCancel, required this.onRetry});

  final MediaEngineUiState state;
  final VoidCallback onStart;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exporting = state.exporting;
    return PsGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            switch (state.phase) {
              MediaEnginePhase.exporting => 'Exporting…',
              MediaEnginePhase.done => 'Export complete',
              MediaEnginePhase.error => 'Export error',
              MediaEnginePhase.cancelled => 'Export cancelled',
              _ => 'Ready to export',
            },
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (exporting) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: state.progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
            const SizedBox(height: 8),
            Text('${(state.progress * 100).round()}%', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            PsButton.primary(label: 'Cancel export', icon: Icons.stop_rounded, onPressed: onCancel),
          ] else if (state.phase == MediaEnginePhase.done) ...[
            const SizedBox(height: 8),
            if (state.validation != null)
              _InlineNote(
                icon: state.validation!.ok ? Icons.verified_rounded : Icons.error_outline_rounded,
                color: state.validation!.ok ? AppColors.aqua : AppColors.danger,
                text: state.validation!.ok
                    ? 'Output validated · ${_mb(state.validation!.sizeBytes)} · ${state.validation!.width}x${state.validation!.height}'
                    : 'Output validation failed: ${state.validation!.reason}',
              ),
            const SizedBox(height: 8),
            if (state.outputPath != null)
              _InlineNote(icon: Icons.folder_open_rounded, color: AppColors.electricBlueBright, text: state.outputPath!),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: CompactActionButton(icon: Icons.refresh_rounded, label: 'Export again', onPressed: onRetry)),
          ] else if (state.phase == MediaEnginePhase.error) ...[
            const SizedBox(height: 8),
            _InlineNote(icon: Icons.error_outline_rounded, color: AppColors.danger, text: state.error ?? 'Export failed.'),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: CompactActionButton(icon: Icons.refresh_rounded, label: 'Retry', onPressed: onRetry)),
          ] else if (state.phase == MediaEnginePhase.cancelled) ...[
            const SizedBox(height: 8),
            _InlineNote(icon: Icons.stop_circle_outlined, color: AppColors.amber, text: 'Export was cancelled by you.'),
          ] else ...[
            const SizedBox(height: 10),
            PsButton.primary(label: 'Start export', icon: Icons.play_arrow_rounded, onPressed: onStart),
          ],
        ],
      ),
    );
  }

  String _mb(int? bytes) {
    if (bytes == null) return '?';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.entries, required this.loading, required this.onRefresh});

  final List<RenderHistoryEntry> entries;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (entries.isEmpty) {
      return loading
          ? const Padding(padding: EdgeInsets.all(8), child: Center(child: SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))))
          : const SizedBox.shrink();
    }
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_rounded, size: 18),
              const SizedBox(width: 8),
              Text('Render history', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              CompactActionButton(icon: Icons.refresh_rounded, label: 'Refresh', onPressed: onRefresh),
            ],
          ),
          const SizedBox(height: 8),
          for (final e in entries.take(12)) ...[
            _HistoryTile(entry: e),
            if (e != entries.take(12).last) const Divider(height: 12),
          ],
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});
  final RenderHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (entry.status) {
      RenderHistoryEntry.statusDone => AppColors.aqua,
      RenderHistoryEntry.statusError => AppColors.danger,
      RenderHistoryEntry.statusCancelled => AppColors.amber,
      _ => AppColors.electricBlueBright,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.circle, size: 8, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.inputRef, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  entry.error ?? (entry.outputPath ?? 'no output'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                ),
              ],
            ),
          ),
          Text(entry.status.toUpperCase(), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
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
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}