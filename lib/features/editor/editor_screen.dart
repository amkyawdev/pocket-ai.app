import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../core/utils/time_format.dart';
import '../../services/editing/timeline_controller.dart';
import '../../shared/models/timeline.dart';
import '../../shared/widgets/compact_action_button.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/placeholder_thumbnail.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  TimelineController? _controller;
  double _zoom = 14; // px per second
  final ScrollController _hScroll = ScrollController();

  TimelineController _ensureController(WidgetRef ref) {
    var controller = ref.read(editorSessionProvider);
    if (controller == null) {
      controller = TimelineController();
      ref.read(editorSessionProvider.notifier).state = controller;
    }
    return controller;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller ??= _ensureController(ref);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Column(
          children: [
            _PreviewPane(controller: controller),
            _TransportBar(controller: controller),
            const Divider(height: 1),
            _ToolRail(controller: controller),
            const Divider(height: 1),
            _Timeline(controller: controller, zoom: _zoom, hScroll: _hScroll),
            _ZoomBar(zoom: _zoom, onChanged: (v) => setState(() => _zoom = v)),
            const Divider(height: 1),
            _BottomBar(controller: controller),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }
}

/// Simulated preview. Shows placeholder frames — real frame decoding needs a
/// video renderer, documented under docs/editor.md.
class _PreviewPane extends StatelessWidget {
  const _PreviewPane({required this.controller});

  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final model = controller.model;
    final playhead = controller.playheadMs;
    final activeVideo = _activeClip(model, ClipType.video, playhead);
    final activeText = _activeClip(model, ClipType.text, playhead);
    final activeSub = _activeClip(model, ClipType.subtitle, playhead);

    return Container(
      color: const Color(0xFF05050A),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Stack(
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: PlaceholderThumbnail(
                      seed: activeVideo?.colorSeed ?? 0,
                      icon: activeVideo == null
                          ? Icons.movie_creation_outlined
                          : Icons.movie_outlined,
                      label: '',
                      rounded: 12,
                    ),
                  ),
                ),
              ),
              if (activeText != null)
                Positioned(
                  top: 26,
                  left: 12,
                  right: 12,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        activeText.payload.isNotEmpty
                            ? activeText.payload
                            : activeText.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              if (activeSub != null)
                Positioned(
                  bottom: 18,
                  left: 12,
                  right: 12,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        activeSub.payload.isNotEmpty
                            ? activeSub.payload
                            : activeSub.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color:
                              activeSub.filter == 'none' ||
                                  activeSub.filter.isEmpty
                              ? Colors.white
                              : AppColors.aqua,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'PREVIEW',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${activeVideo?.label ?? 'No clip'} • '
            '${TimeFormat.clock(playhead)} / ${TimeFormat.clock(model.durationMs)}'
            '${controller.speedActive ? ' • ${controller.speed}×' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  TimelineClip? _activeClip(TimelineModel model, ClipType type, int at) {
    for (final track in model.tracks) {
      if (track.type != type) continue;
      for (final clip in track.clips) {
        if (at >= clip.startMs && at <= clip.endMs) return clip;
      }
    }
    return null;
  }
}

class _TransportBar extends StatelessWidget {
  const _TransportBar({required this.controller});

  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = controller.durationMs;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: Row(
        children: [
          CompactActionButton(
            icon: Icons.undo_rounded,
            label: 'Undo',
            onPressed: controller.canUndo ? controller.undo : null,
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.redo_rounded,
            label: 'Redo',
            onPressed: controller.canRedo ? controller.redo : null,
          ),
          const Spacer(),
          IconButton(
            onPressed: () => controller.seek(controller.playheadMs - 1000),
            icon: const Icon(Icons.replay_10_rounded, size: 22),
          ),
          _PlayPause(controller: controller),
          IconButton(
            onPressed: () => controller.seek(controller.playheadMs + 1000),
            icon: const Icon(Icons.forward_10_rounded, size: 22),
          ),
          const Spacer(),
          Text(
            '${TimeFormat.clock(controller.playheadMs)} / ${TimeFormat.clock(duration)}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayPause extends StatelessWidget {
  const _PlayPause({required this.controller});
  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.violet,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: controller.togglePlay,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            controller.isPlaying
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            color: Colors.white,
            size: 26,
          ),
        ),
      ),
    );
  }
}

class _ToolRail extends StatelessWidget {
  const _ToolRail({required this.controller});

  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    final hasSelection = controller.selectedClip != null;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          CompactActionButton(
            icon: Icons.content_cut_rounded,
            label: 'Split',
            onPressed: controller.selectedClip != null
                ? controller.splitAtPlayhead
                : null,
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.cut_rounded,
            label: 'Trim',
            onPressed: hasSelection
                ? () => _trimDialog(context, controller)
                : null,
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.delete_outline_rounded,
            label: 'Cut',
            danger: true,
            onPressed: hasSelection ? controller.deleteSelected : null,
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.title_rounded,
            label: 'Text',
            onPressed: () => _addRichClip(controller, ClipType.text),
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.record_voice_over_rounded,
            label: 'Voiceover',
            onPressed: () => _addRichClip(controller, ClipType.voiceover),
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.closed_caption_outlined,
            label: 'Subtitle',
            onPressed: () => _addRichClip(controller, ClipType.subtitle),
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.auto_fix_high_rounded,
            label: 'Filter',
            onPressed: hasSelection ? () => _cycleFilter(controller) : null,
          ),
          const SizedBox(width: 6),
          CompactActionButton(
            icon: Icons.speed_rounded,
            label: 'Speed',
            onPressed: () => _speedDialog(context, controller),
          ),
        ],
      ),
    );
  }

  void _addRichClip(TimelineController controller, ClipType type) {
    controller.addClip(
      TimelineClip(
        id: '${type.name}_${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        label: _defaultLabel(type),
        startMs: controller.playheadMs,
        durationMs: 3000,
        payload: _defaultPayload(type),
        colorSeed: controller.model.allClips().length,
      ),
    );
  }

  String _defaultLabel(ClipType type) => switch (type) {
    ClipType.text => 'Text overlay',
    ClipType.voiceover => 'Voiceover',
    ClipType.subtitle => 'New subtitle',
    _ => 'Clip',
  };

  String _defaultPayload(ClipType type) => switch (type) {
    ClipType.subtitle => 'Caption text',
    ClipType.text => 'Text',
    _ => '',
  };

  void _cycleFilter(TimelineController controller) {
    final effects = ClipEffects.all;
    final current = controller.selectedClip?.filter ?? '';
    final next = effects[(effects.indexOf(current) + 1) % effects.length];
    controller.applyFilter(next == ClipEffects.none ? '' : next);
  }

  Future<void> _speedDialog(
    BuildContext context,
    TimelineController controller,
  ) async {
    final value = await showDialog<double>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Playback speed'),
        children: [
          for (final speed in const [0.5, 1.0, 1.5, 2.0])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, speed),
              child: Text(
                '${speed}×',
                style: TextStyle(
                  color: controller.speed == speed
                      ? AppColors.electricBlue
                      : null,
                  fontWeight: controller.speed == speed
                      ? FontWeight.w800
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
    if (value != null) controller.setSpeed(value);
  }

  Future<void> _trimDialog(
    BuildContext context,
    TimelineController controller,
  ) async {
    final clip = controller.selectedClip;
    if (clip == null) return;
    final start = TextEditingController(text: TimeFormat.clock(clip.startMs));
    final end = TextEditingController(text: TimeFormat.clock(clip.endMs));
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Trim clip'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: start,
                decoration: const InputDecoration(labelText: 'Start (mm:ss)'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: end,
                decoration: const InputDecoration(labelText: 'End (mm:ss)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final s = _parseClock(start.text);
      final e = _parseClock(end.text);
      if (s == null || e == null || e <= s) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trim times must be valid mm:ss and end > start.'),
          ),
        );
      } else {
        controller.trimSelected(startMs: s * 1000, endMs: e * 1000);
      }
    }
  }

  static int? _parseClock(String input) {
    final parts = input.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]);
      final s = int.tryParse(parts[1]);
      if (m == null || s == null) return null;
      return m * 60 + s;
    }
    if (parts.length == 3) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final s = int.tryParse(parts[2]);
      if (h == null || m == null || s == null) return null;
      return h * 3600 + m * 60 + s;
    }
    return null;
  }
}

/// Multi-track timeline with proportional clip blocks and a draggable seek.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.controller,
    required this.zoom,
    required this.hScroll,
  });

  final TimelineController controller;
  final double zoom;
  final ScrollController hScroll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final model = controller.model;
    final pxPerMs = zoom / 1000;
    final width = math.max(
      MediaQuery.of(context).size.width,
      model.durationMs * pxPerMs + 80,
    );

    // Ruler + tracks.
    return SizedBox(
      height: 190,
      child: Scrollbar(
        controller: hScroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: hScroll,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Stack(
              children: [
                _Ruler(model: model, pxPerMs: pxPerMs),
                Positioned(
                  top: 22,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    children: [
                      for (final track in model.tracks)
                        Expanded(
                          child: _TrackRow(
                            track: track,
                            pxPerMs: pxPerMs,
                            selectedId: controller.selectedClipId,
                            onTapClip: controller.select,
                            theme: theme,
                          ),
                        ),
                    ],
                  ),
                ),
                // Playhead.
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: controller.playheadMs * pxPerMs,
                  child: Container(
                    width: 2,
                    color: AppColors.pink,
                    child: const Align(
                      alignment: Alignment.topCenter,
                      child: Icon(
                        Icons.arrow_drop_down_rounded,
                        color: AppColors.pink,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                // Tap layer to seek.
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTapDown: (d) {
                      controller.seek((d.localPosition.dx / pxPerMs).round());
                    },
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

class _Ruler extends StatelessWidget {
  const _Ruler({required this.model, required this.pxPerMs});
  final TimelineModel model;
  final double pxPerMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondPx = 1000 * pxPerMs;
    final steps = (model.durationMs / 1000).ceil() + 1;
    return SizedBox(
      height: 22,
      child: Stack(
        children: [
          for (var s = 0; s <= steps; s++)
            Positioned(
              left: s * secondPx + 8,
              top: 4,
              child: Text(
                TimeFormat.clock(s * 1000),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 9,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.pxPerMs,
    required this.selectedId,
    required this.onTapClip,
    required this.theme,
  });

  final TimelineTrack track;
  final double pxPerMs;
  final String? selectedId;
  final ValueChanged<String?> onTapClip;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.4,
            ),
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          ),
        ),
        for (final clip in track.clips)
          Positioned(
            left: clip.startMs * pxPerMs + 8,
            width: math.max(24, clip.durationMs * pxPerMs - 4),
            top: 3,
            bottom: 3,
            child: _ClipBlock(
              clip: clip,
              selected: clip.id == selectedId,
              onTap: () => onTapClip(clip.id),
            ),
          ),
      ],
    );
  }
}

class _ClipBlock extends StatelessWidget {
  const _ClipBlock({
    required this.clip,
    required this.selected,
    required this.onTap,
  });

  final TimelineClip clip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _clipColor(clip.type);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          color: color.withValues(alpha: 0.85),
          border: Border.all(
            color: selected ? Colors.white : Colors.black38,
            width: selected ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Stack(
          children: [
            if (clip.filter.isNotEmpty)
              Positioned(
                right: 3,
                top: 2,
                child: Icon(
                  Icons.auto_fix_high_rounded,
                  size: 10,
                  color: Colors.white,
                ),
              ),
            Center(
              child: Text(
                clip.label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _clipColor(ClipType type) => switch (type) {
    ClipType.video => AppColors.electricBlue.withValues(alpha: 0.85),
    ClipType.text => AppColors.violet.withValues(alpha: 0.85),
    ClipType.audio => AppColors.aqua.withValues(alpha: 0.7),
    ClipType.voiceover => AppColors.pink.withValues(alpha: 0.8),
    ClipType.subtitle => AppColors.amber.withValues(alpha: 0.75),
  };
}

class _ZoomBar extends StatelessWidget {
  const _ZoomBar({required this.zoom, required this.onChanged});
  final double zoom;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Row(
        children: [
          const Icon(Icons.zoom_out_rounded, size: 16),
          Expanded(
            child: Slider(
              min: 4,
              max: 60,
              value: zoom.clamp(4, 60),
              onChanged: onChanged,
            ),
          ),
          const Icon(Icons.zoom_in_rounded, size: 16),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.controller});
  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: CompactActionButton(
              icon: Icons.movie_filter_outlined,
              label: 'Render export',
              onPressed: () => context.go(GoRoutes.render),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: CompactActionButton(
                icon: Icons.save_outlined,
                label: 'Save project',
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Timeline saved locally (demo build).'),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Demo status shown above the timeline.
class EditorDemoNotice extends StatelessWidget {
  const EditorDemoNotice({super.key, required this.playingSimulated});

  final bool playingSimulated;

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: DemoBanner(
        text:
            'Preview is simulated in this build — real frame playback needs a '
            'video renderer (see docs/editor.md).',
      ),
    );
  }
}
