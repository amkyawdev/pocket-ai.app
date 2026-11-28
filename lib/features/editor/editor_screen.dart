import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../core/utils/time_format.dart';
import '../../shared/widgets/compact_action_button.dart';
import '../../shared/widgets/placeholder_thumbnail.dart';
import '../../shared/widgets/ps_button.dart';
import '../subtitles/subtitles_screen.dart';
import '../../shared/models/movie_recap.dart';

/// Editing Studio — real live preview of the project video (video_player) with
/// play/pause/seek + subtitle overlay, plus a timeline strip and tool rail.
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  VideoPlayerController? _video;
  bool _initializing = false;
  String? _error;
  String? _loadedPath;
  String? _requestedPath;
  RangeValues? _trimDraft;
  bool _showTrim = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) { if (mounted) _loadCurrentProjectVideo(); },
    );
  }

  Future<void> _loadCurrentProjectVideo() async {
    final project = ref.read(movieRecapControllerProvider).current;
    final path = project?.sourcePath;
    if (path != null) await _openVideo(path);
  }

  void _clearVideo() {
    _loadGeneration++;
    final previous = _video;
    previous?.removeListener(_onTick);
    setState(() {
      _video = null;
      _loadedPath = null;
      _requestedPath = null;
      _initializing = false;
      _error = null;
      _trimDraft = null;
    });
    previous?.dispose();
  }

  Future<void> _openVideo(String path) async {
    if (!mounted || _loadedPath == path || _requestedPath == path) return;
    final generation = ++_loadGeneration;
    final previous = _video;
    previous?.removeListener(_onTick);
    setState(() {
      _video = null;
      _loadedPath = null;
      _requestedPath = path;
      _initializing = true;
      _error = null;
      _trimDraft = null;
    });
    VideoPlayerController? next;
    try {
      await previous?.dispose();
      final file = File(path);
      if (!await file.exists()) {
        throw Exception('Video file not found. Choose another video.');
      }
      next = VideoPlayerController.file(file);
      await next.initialize();
      await next.setLooping(true);
      if (!mounted || generation != _loadGeneration) {
        await next.dispose();
        return;
      }
      next.addListener(_onTick);
      setState(() {
        _video = next;
        _loadedPath = path;
        _requestedPath = null;
        _initializing = false;
      });
    } catch (error) {
      await next?.dispose();
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _requestedPath = null;
        _initializing = false;
        _error = 'Could not open video: ${error.toString().replaceFirst('Exception: ', '')}';
      });
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  Future<void> _pickVideo() async {
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final ok = await controller.importVideo();
    if (ok && mounted) {
      final project = ref.read(movieRecapControllerProvider).current;
      if (project?.sourcePath != null) await _openVideo(project!.sourcePath!);
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    _video?.removeListener(_onTick);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(movieRecapControllerProvider, (previous, next) {
      final oldPath = previous?.current?.sourcePath;
      final newPath = next.current?.sourcePath;
      if (oldPath == newPath) return;
      if (newPath == null) {
        _clearVideo();
      } else {
        _openVideo(newPath);
      }
    });
    final state = ref.watch(movieRecapControllerProvider);
    final project = state.current;
    final theme = Theme.of(context);

    return Column(
      children: [
        // Top bar: project + save/export
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: Row(
            children: [
              const Icon(Icons.movie_creation_outlined, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  project?.title ?? 'Editing Studio',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              CompactActionButton(
                icon: Icons.ios_share_rounded,
                label: 'Export',
                active: true,
                onPressed: project?.sourcePath == null ? null : () => context.go(GoRoutes.render, extra: project),
              ),
            ],
          ),
        ),
        // Preview
        Expanded(
          flex: 3,
          child: Container(
            color: const Color(0xFF05050A),
            padding: const EdgeInsets.all(12),
            child: _buildPreview(context),
          ),
        ),
        if (_error != null && _video != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ),
        // Playback controls
        _Transport(video: _video, onPick: _pickVideo),
        // Timeline strip
        _TimelineStrip(
          project: project,
          video: _video,
          onSeek: (ms) {
            _video?.seekTo(Duration(milliseconds: ms));
          },
        ),
        // Tool rail
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: _ToolRail(
            onSubtitles: _openSubtitles,
            onTrim: () => setState(() => _showTrim = !_showTrim),
            trimOpen: _showTrim,
            onExport: project?.sourcePath == null ? null : () => context.go(GoRoutes.render, extra: project),
          ),
        ),
        if (_showTrim)
          Flexible(
            child: SingleChildScrollView(child: _trimSpeedPanel(context)),
          ),
      ],
    );
  }

  void _openSubtitles() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.9,
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.closed_caption_outlined),
              title: const Text('Subtitles'),
              subtitle: const Text('Import and edit an SRT or TXT file'),
              trailing: IconButton(
                tooltip: 'Close subtitles',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Imported subtitles appear in preview for this session. Export SRT separately; edits are not saved with the project or included in video export.',
              ),
            ),
            const Expanded(child: SubtitlesScreen()),
          ],
        ),
      ),
    );
  }

  /// Trim and speed settings for the current project.
  Widget _trimSpeedPanel(BuildContext context) {
    final theme = Theme.of(context);
    final project = ref.read(movieRecapControllerProvider).current;
    if (project == null) return const SizedBox.shrink();
    final maxMs = (project.media?.durationMs ?? 0) > 0
        ? project.media!.durationMs.toDouble()
        : (project.trimEndMs > 0 ? project.trimEndMs.toDouble() : 30000.0);
    final start = (_trimDraft?.start ?? project.trimStartMs.toDouble()).clamp(0.0, maxMs);
    final end = (_trimDraft?.end ?? (project.trimEndMs > 0 ? project.trimEndMs.toDouble() : maxMs))
        .clamp(start, maxMs);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Trim',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${TimeFormat.clock(start.round())} – ${TimeFormat.clock(end.round())}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.electricBlueBright,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          RangeSlider(
            values: RangeValues(start, end),
            max: maxMs,
            onChangeEnd: (v) {
              controller.saveProject(project.copyWith(
                trimStartMs: v.start.round(),
                trimEndMs: v.end.round(),
              ));
              setState(() => _trimDraft = null);
            },
            onChanged: (v) => setState(() => _trimDraft = v),
          ),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Speed',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              for (final s in const [0.5, 1.0, 1.5, 2.0]) ...[
                ChoiceChip(
                  label: Text('${s}×'),
                  selected: project.speed == s,
                  onSelected: (_) =>
                      controller.saveProject(project.copyWith(speed: s)),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreview(BuildContext context) {
    if (_initializing) {
      return const Center(child: CircularProgressIndicator());
    }
    final video = _video;
    if (video == null || !video.value.isInitialized) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaceholderThumbnail(
              width: 180,
              height: 120,
              seed: 1,
              label: 'No video loaded',
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ),
            PsButton.primary(
              label: 'Choose video to edit',
              icon: Icons.video_file_outlined,
              expand: false,
              onPressed: _pickVideo,
            ),
          ],
        ),
      );
    }
    final project = ref.read(movieRecapControllerProvider).current;
    final ms = video.value.position.inMilliseconds;
    final doc = ref.watch(subtitlesControllerProvider).doc;
    String? subtitle;
    if (doc != null) {
      for (final cue in doc.cues) {
        if (ms >= cue.startMs && ms < cue.endMs) {
          subtitle = cue.text;
          break;
        }
      }
    } else {
      subtitle = _subtitleAt(project, ms);
    }
    return Center(
      child: AspectRatio(
        aspectRatio: video.value.aspectRatio == 0
            ? 9 / 16
            : video.value.aspectRatio,
        child: Stack(
          children: [
            VideoPlayer(video),
            if (subtitle != null && subtitle.isNotEmpty)
              Positioned(
                left: 8,
                right: 8,
                bottom: 14,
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
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _subtitleAt(project, int ms) {
    final script = project?.script;
    if (script == null) return null;
    for (final s in script.scenes) {
      if (ms >= s.startMs && ms <= s.startMs + s.durationMs) {
        return s.subtitle.isNotEmpty ? s.subtitle : s.narration;
      }
    }
    return null;
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.video, required this.onPick});
  final VideoPlayerController? video;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = video != null && video!.value.isInitialized;
    final position = ready ? video!.value.position.inMilliseconds : 0;
    final duration = ready ? video!.value.duration.inMilliseconds : 0;
    void seekBy(int delta) {
      if (!ready) return;
      final target = (position + delta).clamp(0, duration);
      video!.seekTo(Duration(milliseconds: target));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back 10 seconds',
                onPressed: ready ? () => seekBy(-10000) : null,
                icon: const Icon(Icons.replay_10_rounded),
              ),
              IconButton(
                tooltip: ready && video!.value.isPlaying ? 'Pause' : 'Play',
                onPressed: ready
                    ? () => video!.value.isPlaying ? video!.pause() : video!.play()
                    : null,
                icon: Icon(
                  ready && video!.value.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded,
                  size: 36,
                  color: ready ? AppColors.violetBright : null,
                ),
              ),
              IconButton(
                tooltip: 'Forward 10 seconds',
                onPressed: ready ? () => seekBy(10000) : null,
                icon: const Icon(Icons.forward_10_rounded),
              ),
              Expanded(
                child: Text(
                  '${TimeFormat.clock(position)} / ${TimeFormat.clock(duration)}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Choose video',
                onPressed: onPick,
                icon: const Icon(Icons.video_library_outlined),
              ),
            ],
          ),
          Slider(
            value: position.clamp(0, duration).toDouble(),
            max: duration > 0 ? duration.toDouble() : 1,
            onChanged: ready && duration > 0
                ? (v) => video!.seekTo(Duration(milliseconds: v.round()))
                : null,
          ),
        ],
      ),
    );
  }
}

class _TimelineStrip extends StatelessWidget {
  const _TimelineStrip({
    required this.project,
    required this.video,
    required this.onSeek,
  });
  final MovieRecapProject? project;
  final VideoPlayerController? video;
  final ValueChanged<int> onSeek;

  @override
  Widget build(BuildContext context) {
    final duration = video?.value.isInitialized == true
        ? video!.value.duration.inMilliseconds
        : 0;
    final theme = Theme.of(context);
    return SizedBox(
      height: 68,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: duration <= 0
            ? Center(
                child: Text('Choose a video to use the timeline',
                    style: theme.textTheme.bodySmall),
              )
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 8,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final time = (duration * i / 8).round();
                  return Material(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onSeek(time),
                      child: SizedBox(
                        width: 72,
                        child: Center(
                          child: Text(TimeFormat.clock(time),
                              style: theme.textTheme.labelMedium),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ToolRail extends StatelessWidget {
  const _ToolRail({required this.onSubtitles, required this.onExport, required this.onTrim, required this.trimOpen});
  final VoidCallback onSubtitles;
  final VoidCallback? onExport;
  final VoidCallback onTrim;
  final bool trimOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CompactActionButton(
            icon: Icons.tune_rounded,
            label: 'Trim & speed',
            active: trimOpen,
            onPressed: onTrim,
          ),
          CompactActionButton(
            icon: Icons.closed_caption_outlined,
            label: 'Subtitles',
            onPressed: onSubtitles,
          ),
          CompactActionButton(
            icon: Icons.ios_share_rounded,
            label: 'Export',
            onPressed: onExport,
          ),
        ],
      ),
    );
  }
}
