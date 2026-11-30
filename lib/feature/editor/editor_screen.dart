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
import 'package:pocket_studio/domain/timeline/timeline_controller.dart';
import 'package:pocket_studio/domain/timeline/timeline_editor.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';
import 'package:pocket_studio/media/transformer/media_engine_handoff.dart';
import 'package:pocket_studio/domain/timeline/timeline.dart';
import 'package:pocket_studio/core/designsystem/widgets/placeholder_thumbnail.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/feature/subtitles/subtitles_screen.dart';

/// Editing Studio — mobile-first multi-track editor. Clips, voiceover segments
/// and subtitles imported from an Auto Recap flow land on the timeline via the
/// session [TimelineController] seeded by `RecapController`.
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

enum _Ratio {
  portrait9x16('9:16', 9 / 16),
  landscape16x9('16:9', 16 / 9),
  square4x5('4:5', 4 / 5);

  const _Ratio(this.label, this.value);
  final String label;
  final double value;
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  final _titleCtrl = TextEditingController();
  late TimelineController _timeline;
  bool _ownsTimeline = false;
  _Ratio _ratio = _Ratio.portrait9x16;
  double _pxPerSecond = 60;
  bool _fullscreen = false;

  SubtitleDocument? _subtitleDoc;
  int? _draftStartMs;
  int? _draftTrimStartMs;
  int? _draftTrimEndMs;

  // Movable on-player subtitle overlay (preview). Position is normalised
  // (0..1) within the preview surface; scale multiplies the base font size.
  bool _overlayEnabled = true;
  Offset _overlayOffset = const Offset(0.12, 0.76);
  double _overlayScale = 1.0;
  _SubtitleStyleConfig _subtitleStyle = const _SubtitleStyleConfig();
  Timer? _overlaySaveTimer;
  String _overlayKey = 'default';

  VideoPlayerController? _video;
  bool _initializing = false;
  String? _error;
  String? _loadedPath;
  String? _requestedPath;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    final session = ref.read(editorSessionProvider);
    if (session != null) {
      _timeline = session;
    } else {
      _timeline = TimelineController();
      _ownsTimeline = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _seedFromProject();
      });
    }
    _timeline.addListener(_onTimeline);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadCurrentProjectVideo();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadOverlay();
    });
  }

  void _onTimeline() {
    if (mounted) setState(() {});
  }

  void _seedFromProject() {
    if (!_ownsTimeline) return;
    final project = ref.read(movieRecapControllerProvider).current;
    if (project?.script != null && _timeline.model.allClips().isEmpty) {
      _timeline.loadFromScript(project!.script!);
    }
  }

  @override
  void dispose() {
    _overlaySaveTimer?.cancel();
    _loadGeneration++;
    _timeline.removeListener(_onTimeline);
    if (_ownsTimeline) _timeline.dispose();
    _video?.removeListener(_onTick);
    _video?.dispose();
    _titleCtrl.dispose();
    _restoreSystemChrome();
    super.dispose();
  }

  void _enterFullscreen() {
    setState(() => _fullscreen = true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  void _exitFullscreen() {
    setState(() => _fullscreen = false);
    _restoreSystemChrome();
  }

  void _restoreSystemChrome() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  // ---- video loading ------------------------------------------------------
  Future<void> _loadCurrentProjectVideo() async {
    final project = ref.read(movieRecapControllerProvider).current;
    final path = project?.sourcePath;
    if (path != null) await _openVideo(path);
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
        _error =
            'Could not open video: ${error.toString().replaceFirst('Exception: ', '')}';
      });
    }
  }

  Future<void> _pickVideo() async {
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final ok = await controller.importVideo();
    if (ok && mounted) {
      final project = ref.read(movieRecapControllerProvider).current;
      if (project?.sourcePath != null) await _openVideo(project!.sourcePath!);
    }
  }

  // ---- timeline helpers ---------------------------------------------------
  TimelineClip? get _selected => _timeline.selectedClip;

  int get _durationMs {
    final video = _video;
    if (video != null && video.value.isInitialized) {
      final d = video.value.duration.inMilliseconds;
      return d > _timeline.durationMs ? d : _timeline.durationMs;
    }
    return _timeline.durationMs;
  }

  void _addClip(ClipType type, String label, {String payload = ''}) {
    final start = _timeline.playheadMs;
    final duration = type == ClipType.audio ? 15000 : 6000;
    _draftStartMs = null;
    _timeline.addClip(
      TimelineClip(
        id: '${type.name}_${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        label: label,
        startMs: start,
        durationMs: duration,
        payload: payload,
        colorSeed: type == ClipType.video ? 1 : start ~/ 1000,
      ),
    );
  }

  void _syncSubtitleToVoice() {
    final clip = _selected;
    if (clip == null || clip.type != ClipType.subtitle) return;
    final anchors = _timeline.model.allClips().where(
      (c) =>
          c.type == ClipType.voiceover ||
          c.type == ClipType.video,
    );
    TimelineClip? target;
    for (final a in anchors) {
      if (clip.startMs >= a.startMs && clip.startMs < a.endMs) {
        target = a;
        break;
      }
    }
    target ??= anchors.firstWhere(
      (a) => a.endMs > clip.startMs,
      orElse: () => anchors.isNotEmpty ? anchors.first : clip,
    );
    final next = TimelineEditor.trimClip(
      _timeline.model,
      clip.id,
      startMs: target.startMs,
      endMs: target.endMs,
    );
    if (next != _timeline.model) {
      _timeline.trimSelected(startMs: target.startMs, endMs: target.endMs);
    }
  }

  // ---- render / export ----------------------------------------------------
  /// Export opens the single Render & Export page (one render UI, not two).
  Future<void> _openExport() async {
    final project = ref.read(movieRecapControllerProvider).current;
    if (project?.sourcePath != null) {
      context.go(GoRoutes.render, extra: project);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a video source before rendering.')),
      );
    }
  }

  // ---- build --------------------------------------------------------------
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

    if (_fullscreen) return _fullscreenPreview(context);

    final project = ref.watch(movieRecapControllerProvider).current;
    final mutedIds = <String>{
      for (final c in _timeline.model.allClips())
        if (c.isMuted) c.id,
    };
    final subtitleStyles = <String, String>{
      for (final c in _timeline.model.allClips())
        if (c.style.isNotEmpty) c.id: c.style,
    };
    final topBar = _EditorTopBar(
      titleController: _titleCtrl,
      initialTitle: project?.title ?? 'Untitled project',
      ratio: _ratio,
      canUndo: _timeline.canUndo,
      canRedo: _timeline.canRedo,
      onToggleRatio: () => _cycleRatio(),
      onUndo: () => _timeline.undo(),
      onRedo: () => _timeline.redo(),
      onExport: _openExport,
    );
    final preview = _previewStage(context, project);
    final playback = _PlaybackBar(
      video: _video,
      onPick: _pickVideo,
      onFullscreen: _enterFullscreen,
    );
    final timeline = _TimelineRack(
      durationMs: _durationMs,
      playheadMs: _timeline.playheadMs,
      pxPerSecond: _pxPerSecond,
      selectedClipId: _timeline.selectedClipId,
      mutedIds: mutedIds,
      subtitlePresets: subtitleStyles,
      draftStartMs: _draftStartMs,
      draftTrimStartMs: _draftTrimStartMs,
      draftTrimEndMs: _draftTrimEndMs,
      model: _timeline.model,
      onZoom: (delta) => setState(
        () => _pxPerSecond = (_pxPerSecond * delta).clamp(24.0, 240.0).toDouble(),
      ),
      onSeek: _timeline.seek,
      onSelect: (id) {
        setState(() {
          _draftStartMs = null;
          _draftTrimStartMs = null;
          _draftTrimEndMs = null;
          _timeline.select(id);
        });
      },
      onMoveDraft: (v) => setState(() => _draftStartMs = v),
      onMoveEnd: _commitMove,
      onTrimDraft: (s, e) => setState(() {
        _draftTrimStartMs = s;
        _draftTrimEndMs = e;
      }),
      onTrimEnd: _commitTrim,
    );
    final toolbar = _EditorToolbar(
      selected: _selected,
      muted: mutedIds,
      onMedia: _pickVideo,
      onAddVoice: () => _addClip(
        ClipType.voiceover,
        'Voiceover ${_timeline.model.tracks.firstWhere((t) => t.type == ClipType.voiceover, orElse: () => const TimelineTrack(type: ClipType.video, clips: [])).clips.length + 1}',
      ),
      onAddSubtitles: _openSubtitles,
      onAddBgm: () => _addClip(ClipType.audio, 'Music / BGM'),
      onCycleRatio: () => _cycleRatio(),
      onSplit: () => _timeline.splitAtPlayhead(),
      onTrim: _openTrimSheet,
      onSpeed: _openSpeedSheet,
      onToggleMute: _toggleMute,
      onDelete: () => _timeline.deleteSelected(),
      onReplace: _pickVideo,
      onEditSubtitle: _openSubtitleEdit,
      onSubtitlePreset: _openSubtitlePresetSheet,
      onSyncSubtitle: _syncSubtitleToVoice,
      onVoiceVolume: _openVoiceSheet,
      onRegenerateTts: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'TTS provider is not configured. Add a key in API Keys & Models.',
            ),
          ),
        );
      },
      onDuplicate: () => _timeline.duplicateSelected(),
      onMoveEarlier: () => _timeline.moveSelectedBy(-500),
      onMoveLater: () => _timeline.moveSelectedBy(500),
      onMedia3: _openMedia3,
      onSubtitleStyle: _openSubtitleStyleSheet,
    );
    final controls = <Widget>[playback, timeline, toolbar];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(GoRoutes.dashboard);
      },
      child: LayoutBuilder(
      builder: (context, constraints) {
        final landscape = constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth >= 640;
        if (landscape) {
          return Column(
            children: [
              topBar,
              Expanded(
                child: Row(
                  children: [
                    Expanded(flex: 3, child: preview),
                    const VerticalDivider(width: 1),
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(
                        child: Column(children: controls),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            topBar,
            Expanded(child: preview),
            Flexible(
              child: SingleChildScrollView(
                child: Column(children: controls),
              ),
            ),
          ],
        );
      },
      ),
    );
  }

  void _cycleRatio() {
    setState(() {
      _ratio = _Ratio.values[
          (_ratio.index + 1) % _Ratio.values.length];
    });
  }

  /// Opens the native Media3 media engine preloaded with the current clip and
  /// the previewed subtitle, so the subtitle can be burned into the export.
  /// Export still requires the `EXPERIMENTAL_MEDIA3` build flag to be active.
  void _openMedia3() {
    final path = _loadedPath;
    if (path == null || path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Load a video before opening the Media3 engine.'),
        ),
      );
      return;
    }
    final subtitle = _subtitleAt(_timeline.playheadMs);
    final hasSubtitle =
        _overlayEnabled && subtitle != null && subtitle.isNotEmpty;
    final handoff = MediaEngineHandoff(
      inputPath: path,
      subtitleText: hasSubtitle ? subtitle : null,
      subtitlePosition: MediaEngineHandoff.positionForOffset(_overlayOffset.dy),
      subtitleFontSize: (_subtitleStyle.fontSize * 3).round().clamp(8, 200),
    );
    context.go(GoRoutes.mediaEngine, extra: handoff);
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
    });
    previous?.dispose();
  }

  void _toggleMute() {
    final clip = _selected;
    if (clip == null) return;
    _timeline.setClipVolume(clip.id, clip.isMuted ? 1.0 : 0.0);
  }

  String? _subtitleAt(int ms) {
    final presetStyle = _selected?.type == ClipType.subtitle
        ? _selected!.style
        : null;
    final doc = _subtitleDoc ?? ref.read(subtitlesControllerProvider).doc;
    if (doc != null) {
      for (final cue in doc.cues) {
        if (ms >= cue.startMs && ms < cue.endMs) return cue.text;
      }
    } else {
      final project = ref.read(movieRecapControllerProvider).current;
      final script = project?.script;
      if (script != null) {
        for (final s in script.scenes) {
          if (ms >= s.startMs && ms <= s.startMs + s.durationMs) {
            return s.subtitle.isNotEmpty ? s.subtitle : s.narration;
          }
        }
      }
    }
    return presetStyle != null ? 'Untitled subtitle' : null;
  }

  void _commitMove(int newStartMs) {
    final clip = _timeline.selectedClip;
    if (clip == null) return;
    _timeline.moveSelectedTo(newStartMs);
    setState(() => _draftStartMs = null);
  }

  void _commitTrim(int startMs, int endMs) {
    _timeline.trimSelected(startMs: startMs, endMs: endMs);
    setState(() {
      _draftTrimStartMs = null;
      _draftTrimEndMs = null;
    });
  }

  Future<void> _openTrimSheet() async {
    final clip = _selected;
    if (clip == null) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _TrimSheet(
        clip: clip,
        onApply: (start, end) {
          Navigator.of(context).pop();
          _timeline.trimSelected(startMs: start, endMs: end);
        },
      ),
    );
  }

  Future<void> _openSpeedSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SpeedSheet(
        current: _timeline.speed,
        onSelect: (s) {
          Navigator.of(context).pop();
          _timeline.setSpeed(s);
        },
      ),
    );
  }

  Future<void> _openVoiceSheet() async {
    final clip = _selected;
    if (clip == null) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _VoiceSheet(
        clip: clip,
        onVolume: (v) => _timeline.setClipVolume(clip.id, v),
      ),
    );
  }

  Future<void> _openSubtitleEdit() async {
    final clip = _selected;
    if (clip == null || clip.type != ClipType.subtitle) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SubtitleEditSheet(
        controller: _timeline,
        clip: clip,
      ),
    );
  }

  Future<void> _openSubtitlePresetSheet() async {
    final clip = _selected;
    if (clip == null || clip.type != ClipType.subtitle) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SubtitlePresetSheet(
        selected: clip.style.isEmpty ? null : clip.style,
        onSelect: (preset) {
          Navigator.of(context).pop();
          _timeline.setClipStyle(clip.id, preset);
        },
      ),
    );
  }

  Future<void> _loadOverlay() async {
    final key =
        ref.read(movieRecapControllerProvider).current?.id ?? 'default';
    _overlayKey = key;
    try {
      final data = await ref.read(subtitleOverlayRepositoryProvider).load(key);
      if (data == null || !mounted) return;
      setState(() {
        _overlayEnabled = data['enabled'] as bool? ?? true;
        _overlayOffset = Offset(
          (data['offsetX'] as num?)?.toDouble() ?? 0.12,
          (data['offsetY'] as num?)?.toDouble() ?? 0.76,
        );
        _overlayScale = (data['scale'] as num?)?.toDouble() ?? 1.0;
        _subtitleStyle = _SubtitleStyleConfig(
          fontFamily: data['fontFamily'] as String? ?? 'Sans',
          fontSize: (data['fontSize'] as num?)?.toDouble() ?? 15,
          bold: data['bold'] as bool? ?? true,
          italic: data['italic'] as bool? ?? false,
          color: Color((data['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF),
          background: data['background'] as bool? ?? true,
          alignment: (data['alignment'] as num?)?.toInt() ?? 1,
        );
      });
    } catch (_) {
      // Corrupt/missing overlay state should never break the editor.
    }
  }

  void _persistOverlay() {
    _overlaySaveTimer?.cancel();
    _overlaySaveTimer = Timer(const Duration(milliseconds: 400), () {
      final data = <String, dynamic>{
        'enabled': _overlayEnabled,
        'offsetX': _overlayOffset.dx,
        'offsetY': _overlayOffset.dy,
        'scale': _overlayScale,
        'fontFamily': _subtitleStyle.fontFamily,
        'fontSize': _subtitleStyle.fontSize,
        'bold': _subtitleStyle.bold,
        'italic': _subtitleStyle.italic,
        'colorValue': _subtitleStyle.color.toARGB32(),
        'background': _subtitleStyle.background,
        'alignment': _subtitleStyle.alignment,
      };
      ref.read(subtitleOverlayRepositoryProvider).save(_overlayKey, data);
    });
  }

  Future<void> _openSubtitleStyleSheet() async {
    final result = await showModalBottomSheet<_SubtitleStyleConfig>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SubtitleStyleSheet(initial: _subtitleStyle),
    );
    if (result != null && mounted) {
      setState(() => _subtitleStyle = result);
      _persistOverlay();
    }
  }

  void _openSubtitles() {
    // Re-seed the editor with the previously applied cues so reopening the
    // dialog continues editing instead of starting from an empty document.
    final seed = _subtitleDoc;
    if (seed != null) {
      ref.read(subtitlesControllerProvider.notifier).loadDocument(seed);
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.62,
        child: Container(
          margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(20),
            ),
            border: Border.all(
              color: AppColors.darkOutline.withValues(alpha: 0.6),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                dense: true,
                leading: const Icon(Icons.closed_caption_outlined),
                title: const Text('Subtitles & translate'),
                subtitle: const Text('Live stream editing over the preview'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: () => _applySubtitles(sheetContext),
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save'),
                    ),
                    IconButton(
                      tooltip: 'Close subtitles',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
              ),
              const Expanded(child: SubtitlesScreen()),
            ],
          ),
        ),
      ),
    );
  }

  /// Saves the imported/edited subtitles and applies them to the timeline so
  /// they appear on the subtitle track and in the preview (survives closing the
  /// dialog).
  Future<void> _applySubtitles(BuildContext sheetContext) async {
    final doc = ref.read(subtitlesControllerProvider).doc;
    if (doc == null || doc.cues.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Import an .srt or .txt file first, then Save.'),
        ),
      );
      return;
    }
    // Persist an .srt copy next to the other subtitle files.
    try {
      await ref.read(subtitleRepositoryProvider).saveSrt(doc);
    } catch (_) {
      // Persistence failure shouldn't block applying to the timeline.
    }
    final clips = <TimelineClip>[
      for (var i = 0; i < doc.cues.length; i++)
        TimelineClip(
          id: 'sub_${i + 1}',
          type: ClipType.subtitle,
          label: doc.cues[i].text,
          startMs: doc.cues[i].startMs,
          durationMs: (doc.cues[i].endMs - doc.cues[i].startMs)
              .clamp(1, 1 << 30),
          payload: doc.cues[i].text,
          colorSeed: i,
        ),
    ];
    _timeline.replaceTrackClips(ClipType.subtitle, clips);
    setState(() => _subtitleDoc = doc);
    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Applied ${clips.length} subtitle cues to the timeline.'),
        ),
      );
    }
  }

  // ---- preview ------------------------------------------------------------
  Widget _previewStage(BuildContext context, MovieRecapProject? project) {
    return Container(
      color: const Color(0xFF05050A),
      padding: const EdgeInsets.all(10),
      child: Stack(
        children: [
          Center(child: _previewSurface(context)),
          Positioned(
            left: 10,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _ratio.label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewSurface(BuildContext context) {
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
              width: _ratio == _Ratio.landscape16x9 ? 170 : 120,
              height: _ratio == _Ratio.portrait9x16 ? 160 : 100,
              seed: 2,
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
              label: 'Choose video',
              icon: Icons.video_file_outlined,
              expand: false,
              onPressed: _pickVideo,
            ),
          ],
        ),
      );
    }
    final ms = video.value.position.inMilliseconds;
    final subtitle = _subtitleAt(ms);
    return Center(
      child: AspectRatio(
        aspectRatio: _ratio.value,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: VideoPlayer(video),
            ),
            if (_ratio == _Ratio.portrait9x16)
              const Positioned.fill(child: IgnorePointer(child: _SafeZoneGuide())),
            if (_overlayEnabled)
              _MovableSubtitleOverlay(
                text: (subtitle != null && subtitle.isNotEmpty)
                    ? subtitle
                    : 'Subtitle preview',
                offset: _overlayOffset,
                scale: _overlayScale,
                style: _subtitleStyle,
                onMove: (o) {
                  setState(() => _overlayOffset = o);
                  _persistOverlay();
                },
                onScale: (s) {
                  setState(() => _overlayScale = s);
                  _persistOverlay();
                },
              ),
            Positioned(
              top: 8,
              right: 8,
              child: _OverlayToggle(
                enabled: _overlayEnabled,
                onTap: () {
                  setState(() => _overlayEnabled = !_overlayEnabled);
                  _persistOverlay();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fullscreenPreview(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _previewSurface(context)),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Exit fullscreen',
                icon: const Icon(Icons.fullscreen_exit_rounded),
                color: Colors.white70,
                onPressed: _exitFullscreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
//  Top navigation & export header
// ===========================================================================
class _EditorTopBar extends StatelessWidget {
  const _EditorTopBar({
    required this.titleController,
    required this.initialTitle,
    required this.ratio,
    required this.canUndo,
    required this.canRedo,
    required this.onToggleRatio,
    required this.onUndo,
    required this.onRedo,
    required this.onExport,
  });

  final TextEditingController titleController;
  final String initialTitle;
  final _Ratio ratio;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onToggleRatio;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.go(GoRoutes.dashboard),
          ),
          Expanded(
            child: TextField(
              controller: titleController,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Project title',
              ),
            ),
          ),
          IconButton(
            tooltip: 'Undo',
            visualDensity: VisualDensity.compact,
            onPressed: canUndo ? onUndo : null,
            icon: const Icon(Icons.undo_rounded, size: 21),
          ),
          IconButton(
            tooltip: 'Redo',
            visualDensity: VisualDensity.compact,
            onPressed: canRedo ? onRedo : null,
            icon: const Icon(Icons.redo_rounded, size: 21),
          ),
          _AspectButton(ratio: ratio, onPressed: onToggleRatio),
          const SizedBox(width: 6),
          PsButton.primary(
            label: 'Export',
            icon: Icons.ios_share_rounded,
            expand: false,
            onPressed: onExport,
          ),
        ],
      ),
    );
  }
}

class _AspectButton extends StatelessWidget {
  const _AspectButton({required this.ratio, required this.onPressed});
  final _Ratio ratio;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Aspect ratio: ${ratio.label}',
      child: Material(
        color: AppColors.violet.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            child: Text(
              ratio.label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.violetBright,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
//  Playback bar
// ===========================================================================
class _PlaybackBar extends StatelessWidget {
  const _PlaybackBar({
    required this.video,
    required this.onPick,
    required this.onFullscreen,
  });

  final VideoPlayerController? video;
  final VoidCallback onPick;
  final VoidCallback onFullscreen;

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
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back 5 seconds',
                visualDensity: VisualDensity.compact,
                onPressed: ready ? () => seekBy(-5000) : null,
                icon: const Icon(Icons.replay_5_rounded),
              ),
              IconButton(
                tooltip: ready && video!.value.isPlaying ? 'Pause' : 'Play',
                onPressed: ready
                    ? () => video!.value.isPlaying
                          ? video!.pause()
                          : video!.play()
                    : null,
                icon: Icon(
                  ready && video!.value.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded,
                  size: 32,
                  color: ready ? AppColors.violetBright : null,
                ),
              ),
              IconButton(
                tooltip: 'Forward 5 seconds',
                visualDensity: VisualDensity.compact,
                onPressed: ready ? () => seekBy(5000) : null,
                icon: const Icon(Icons.forward_5_rounded),
              ),
              Expanded(
                child: Text(
                  '${TimeFormat.clock(position)} / ${TimeFormat.clock(duration)}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Fullscreen',
                visualDensity: VisualDensity.compact,
                onPressed: ready ? onFullscreen : null,
                icon: const Icon(Icons.fullscreen_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Choose video',
                visualDensity: VisualDensity.compact,
                onPressed: onPick,
                icon: const Icon(Icons.video_library_outlined, size: 20),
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

// ===========================================================================
//  Multi-track timeline
// ===========================================================================
class _TimelineRack extends StatelessWidget {
  const _TimelineRack({
    required this.model,
    required this.durationMs,
    required this.playheadMs,
    required this.pxPerSecond,
    required this.selectedClipId,
    required this.mutedIds,
    required this.subtitlePresets,
    required this.draftStartMs,
    required this.draftTrimStartMs,
    required this.draftTrimEndMs,
    required this.onZoom,
    required this.onSeek,
    required this.onSelect,
    required this.onMoveDraft,
    required this.onMoveEnd,
    required this.onTrimDraft,
    required this.onTrimEnd,
  });

  final TimelineModel model;
  final int durationMs;
  final int playheadMs;
  final double pxPerSecond;
  final String? selectedClipId;
  final Set<String> mutedIds;
  final Map<String, String> subtitlePresets;
  final int? draftStartMs;
  final int? draftTrimStartMs;
  final int? draftTrimEndMs;
  final ValueChanged<double> onZoom; // >1 zooms in
  final ValueChanged<int> onSeek;
  final ValueChanged<String?> onSelect;
  final ValueChanged<int> onMoveDraft;
  final ValueChanged<int> onMoveEnd;
  final void Function(int startMs, int endMs) onTrimDraft;
  final void Function(int startMs, int endMs) onTrimEnd;

  List<TimelineClip> _clips(ClipType type) {
    for (final t in model.tracks) {
      if (t.type == type) return t.clips;
    }
    return const [];
  }

  static const int _minClipWidth = 6;

  @override
  Widget build(BuildContext context) {
    final totalPx = (durationMs / 1000 * pxPerSecond)
        .clamp(320, 60000.0)
        .toDouble();
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.darkSurface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.darkOutline.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'Timeline',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Zoom out',
                visualDensity: VisualDensity.compact,
                onPressed: () => onZoom(1 / 1.4),
                icon: const Icon(Icons.zoom_out_rounded, size: 18),
              ),
              IconButton(
                tooltip: 'Zoom in',
                visualDensity: VisualDensity.compact,
                onPressed: () => onZoom(1.4),
                icon: const Icon(Icons.zoom_in_rounded, size: 18),
              ),
              const Spacer(),
              Text(
                TimeFormat.clock(playheadMs),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.electricBlueBright,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: totalPx,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TimelineRuler(
                    durationMs: durationMs,
                    pxPerSecond: pxPerSecond,
                    playheadMs: playheadMs,
                    onSeek: onSeek,
                  ),
                  _TrackRow(
                    label: 'Video',
                    color: AppColors.electricBlue,
                    clips: _clips(ClipType.video),
                    selectedClipId: selectedClipId,
                    pxPerSecond: pxPerSecond,
                    mutedIds: mutedIds,
                    subtitlePresets: subtitlePresets,
                    draftStartMs: draftStartMs,
                    draftTrimStartMs: draftTrimStartMs,
                    draftTrimEndMs: draftTrimEndMs,
                    onSelect: onSelect,
                    onMoveDraft: onMoveDraft,
                    onMoveEnd: onMoveEnd,
                    onTrimDraft: onTrimDraft,
                    onTrimEnd: onTrimEnd,
                    minClipWidth: _minClipWidth,
                  ),
                  _TrackRow(
                    label: 'Voiceover',
                    color: AppColors.pink,
                    clips: _clips(ClipType.voiceover),
                    selectedClipId: selectedClipId,
                    pxPerSecond: pxPerSecond,
                    mutedIds: mutedIds,
                    subtitlePresets: subtitlePresets,
                    draftStartMs: draftStartMs,
                    draftTrimStartMs: draftTrimStartMs,
                    draftTrimEndMs: draftTrimEndMs,
                    onSelect: onSelect,
                    onMoveDraft: onMoveDraft,
                    onMoveEnd: onMoveEnd,
                    onTrimDraft: onTrimDraft,
                    onTrimEnd: onTrimEnd,
                    minClipWidth: _minClipWidth,
                  ),
                  _TrackRow(
                    label: 'Subtitles',
                    color: AppColors.aqua,
                    clips: _clips(ClipType.subtitle),
                    selectedClipId: selectedClipId,
                    pxPerSecond: pxPerSecond,
                    mutedIds: mutedIds,
                    subtitlePresets: subtitlePresets,
                    draftStartMs: draftStartMs,
                    draftTrimStartMs: draftTrimStartMs,
                    draftTrimEndMs: draftTrimEndMs,
                    onSelect: onSelect,
                    onMoveDraft: onMoveDraft,
                    onMoveEnd: onMoveEnd,
                    onTrimDraft: onTrimDraft,
                    onTrimEnd: onTrimEnd,
                    minClipWidth: _minClipWidth,
                  ),
                  _TrackRow(
                    label: 'Music / BGM',
                    color: AppColors.amber,
                    clips: _clips(ClipType.audio),
                    selectedClipId: selectedClipId,
                    pxPerSecond: pxPerSecond,
                    mutedIds: mutedIds,
                    subtitlePresets: subtitlePresets,
                    draftStartMs: draftStartMs,
                    draftTrimStartMs: draftTrimStartMs,
                    draftTrimEndMs: draftTrimEndMs,
                    onSelect: onSelect,
                    onMoveDraft: onMoveDraft,
                    onMoveEnd: onMoveEnd,
                    onTrimDraft: onTrimDraft,
                    onTrimEnd: onTrimEnd,
                    minClipWidth: _minClipWidth,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRuler extends StatelessWidget {
  const _TimelineRuler({
    required this.durationMs,
    required this.pxPerSecond,
    required this.playheadMs,
    required this.onSeek,
  });

  final int durationMs;
  final double pxPerSecond;
  final int playheadMs;
  final ValueChanged<int> onSeek;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragUpdate: (d) {
        final local = d.localPosition.dx;
        onSeek((local / pxPerSecond * 1000).round().clamp(0, durationMs));
      },
      onTapUp: (d) => onSeek((d.localPosition.dx / pxPerSecond * 1000).round().clamp(0, durationMs)),
      child: SizedBox(
        height: 22,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RulerPainter(durationMs, pxPerSecond),
              ),
            ),
            Positioned(
              left: playheadMs / 1000 * pxPerSecond - 1,
              top: 0,
              bottom: 0,
              child: Container(width: 3, color: AppColors.danger),
            ),
          ],
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.durationMs, this.pxPerSecond);
  final int durationMs;
  final double pxPerSecond;

  @override
  void paint(Canvas canvas, Size size) {
    final secPaint = Paint()
      ..color = Colors.white38
      ..strokeWidth = 1;
    final minorPaint = Paint()
      ..color = Colors.white12
      ..strokeWidth = 1;
    final seconds = (durationMs / 1000).ceil();
    for (var s = 0; s <= seconds; s++) {
      final x = s * pxPerSecond;
      final isMajor = s % 5 == 0;
      canvas.drawLine(Offset(x, isMajor ? 14 : 18), Offset(x, 22), isMajor ? secPaint : minorPaint);
      if (isMajor) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${s}s',
            style: const TextStyle(color: Colors.white54, fontSize: 9),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 3, 1));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RulerPainter old) =>
      old.durationMs != durationMs || old.pxPerSecond != pxPerSecond;
}

class _TrackRow extends StatefulWidget {
  const _TrackRow({
    required this.label,
    required this.color,
    required this.clips,
    required this.selectedClipId,
    required this.pxPerSecond,
    required this.mutedIds,
    required this.subtitlePresets,
    required this.draftStartMs,
    required this.draftTrimStartMs,
    required this.draftTrimEndMs,
    required this.onSelect,
    required this.onMoveDraft,
    required this.onMoveEnd,
    required this.onTrimDraft,
    required this.onTrimEnd,
    required this.minClipWidth,
  });

  final String label;
  final Color color;
  final List<TimelineClip> clips;
  final String? selectedClipId;
  final double pxPerSecond;
  final Set<String> mutedIds;
  final Map<String, String> subtitlePresets;
  final int? draftStartMs;
  final int? draftTrimStartMs;
  final int? draftTrimEndMs;
  final ValueChanged<String?> onSelect;
  final ValueChanged<int> onMoveDraft;
  final ValueChanged<int> onMoveEnd;
  final void Function(int startMs, int endMs) onTrimDraft;
  final void Function(int startMs, int endMs) onTrimEnd;
  final int minClipWidth;

  @override
  State<_TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends State<_TrackRow> {
  int? _dragBaseMs;

  @override
  Widget build(BuildContext context) {
    final hasClips = widget.clips.isNotEmpty;
    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.darkSurfaceHigh.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: widget.color.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
          Positioned(
            left: 6,
            top: 2,
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: widget.color.withValues(alpha: 0.9),
              ),
            ),
          ),
          if (!hasClips)
            Positioned(
              left: 8,
              bottom: 4,
              child: Text(
                'Empty track',
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.white30,
                ),
              ),
            ),
          for (final clip in widget.clips)
            _buildClip(clip),
        ],
      ),
    );
  }

  Widget _buildClip(TimelineClip clip) {
    final isSelected = clip.id == widget.selectedClipId;
    final startMs = (isSelected ? widget.draftStartMs : null) ?? clip.startMs;
    final start = startMs / 1000 * widget.pxPerSecond;
    final durationPx = (clip.durationMs / 1000 * widget.pxPerSecond)
        .clamp(widget.minClipWidth.toDouble(), 4000.0)
        .toDouble();
    final color = isSelected
        ? widget.color
        : widget.color.withValues(alpha: 0.55);
    final isMuted = widget.mutedIds.contains(clip.id);
    final preset = widget.subtitlePresets[clip.id];

    Widget child;
    if (clip.type == ClipType.video) {
      child = Row(
        children: [
          Icon(Icons.movie_creation_outlined, size: 13, color: Colors.white70),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              clip.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ),
        ],
      );
    } else if (clip.type == ClipType.voiceover) {
      child = Row(
        children: [
          Icon(
            isMuted ? Icons.volume_off_rounded : Icons.record_voice_over_rounded,
            size: 13,
            color: Colors.white70,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              clip.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ),
        ],
      );
    } else if (clip.type == ClipType.subtitle) {
      child = Row(
        children: [
          Icon(Icons.subtitles_outlined, size: 13, color: Colors.white70),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              clip.label.isEmpty ? (preset ?? 'Subtitle') : clip.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ),
        ],
      );
    } else {
      child = Row(
        children: [
          Icon(
            isMuted ? Icons.music_off_rounded : Icons.music_note_rounded,
            size: 13,
            color: Colors.white70,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              clip.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ),
        ],
      );
    }

    return Positioned(
      left: start,
      top: 5,
      width: durationPx,
      height: 30,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelect(clip.id),
        onHorizontalDragStart: (_) => _dragBaseMs = clip.startMs,
        onHorizontalDragUpdate: (d) {
          if (!isSelected) return;
          final base = _dragBaseMs ?? clip.startMs;
          final deltaMs = (d.delta.dx / widget.pxPerSecond * 1000).round();
          final next = (base + deltaMs).clamp(0, 3600000);
          widget.onMoveDraft(next);
          _dragBaseMs = clip.startMs;
        },
        onHorizontalDragEnd: (_) {
          if (widget.draftStartMs != null) {
            widget.onMoveEnd(widget.draftStartMs!);
          }
          _dragBaseMs = null;
        },
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            border: isSelected
                ? Border.all(color: Colors.white, width: 1.6)
                : null,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: child,
                ),
              ),
              if (isSelected) ...[
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onHorizontalDragStart: (_) {},
                    onHorizontalDragUpdate: (d) {
                      final deltaMs = (d.delta.dx / widget.pxPerSecond * 1000).round();
                      widget.onTrimDraft(
                        (startMs + deltaMs).clamp(0, clip.endMs - 200),
                        clip.endMs,
                      );
                    },
                    onHorizontalDragEnd: (_) {
                      if (widget.draftTrimStartMs != null &&
                          widget.draftTrimEndMs != null) {
                        widget.onTrimEnd(
                          widget.draftTrimStartMs!,
                          widget.draftTrimEndMs!,
                        );
                      }
                    },
                    child: const _TrimHandle(),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onHorizontalDragStart: (_) {},
                    onHorizontalDragUpdate: (d) {
                      final deltaMs = (d.delta.dx / widget.pxPerSecond * 1000).round();
                      widget.onTrimDraft(
                        startMs,
                        (clip.endMs + deltaMs).clamp(startMs + 200, 3600000),
                      );
                    },
                    onHorizontalDragEnd: (_) {
                      if (widget.draftTrimStartMs != null &&
                          widget.draftTrimEndMs != null) {
                        widget.onTrimEnd(
                          widget.draftTrimStartMs!,
                          widget.draftTrimEndMs!,
                        );
                      }
                    },
                    child: const _TrimHandle(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TrimHandle extends StatelessWidget {
  const _TrimHandle();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      color: Colors.black.withValues(alpha: 0.45),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.drag_handle_rounded, size: 10, color: Colors.white),
        ],
      ),
    );
  }
}

// ===========================================================================
//  Context-aware toolbar
// ===========================================================================
class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({
    required this.selected,
    required this.muted,
    required this.onMedia,
    required this.onAddVoice,
    required this.onAddSubtitles,
    required this.onAddBgm,
    required this.onCycleRatio,
    required this.onSplit,
    required this.onTrim,
    required this.onSpeed,
    required this.onToggleMute,
    required this.onDelete,
    required this.onReplace,
    required this.onEditSubtitle,
    required this.onSubtitlePreset,
    required this.onSyncSubtitle,
    required this.onVoiceVolume,
    required this.onRegenerateTts,
    required this.onDuplicate,
    required this.onMoveEarlier,
    required this.onMoveLater,
    required this.onMedia3,
    required this.onSubtitleStyle,
  });

  final TimelineClip? selected;
  final Set<String> muted;
  final VoidCallback onMedia;
  final VoidCallback onAddVoice;
  final VoidCallback onAddSubtitles;
  final VoidCallback onAddBgm;
  final VoidCallback onCycleRatio;
  final VoidCallback onSplit;
  final VoidCallback onTrim;
  final VoidCallback onSpeed;
  final VoidCallback onToggleMute;
  final VoidCallback onDelete;
  final VoidCallback onReplace;
  final VoidCallback onEditSubtitle;
  final VoidCallback onSubtitlePreset;
  final VoidCallback onSyncSubtitle;
  final VoidCallback onVoiceVolume;
  final VoidCallback onRegenerateTts;
  final VoidCallback onDuplicate;
  final VoidCallback onMoveEarlier;
  final VoidCallback onMoveLater;
  final VoidCallback onMedia3;
  final VoidCallback onSubtitleStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = selected?.type;
    final isMuted = selected != null && muted.contains(selected!.id);

    final (title, accent) = switch (type) {
      ClipType.video => ('Video clip', AppColors.electricBlueBright),
      ClipType.subtitle => ('Subtitle clip', AppColors.aqua),
      ClipType.voiceover => ('Voiceover clip', AppColors.violetBright),
      ClipType.audio => ('Audio clip', AppColors.amber),
      ClipType.text => ('Text clip', AppColors.pink),
      _ => ('Timeline', AppColors.violetBright),
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 2, 10, 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.darkSurface.withValues(alpha: 0.94),
            AppColors.darkBackgroundAlt.withValues(alpha: 0.94),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.darkOutline.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_iconFor(type), size: 13, color: accent),
                    const SizedBox(width: 5),
                    Text(
                      title,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  selected == null
                      ? 'Tap a clip on the timeline to edit it'
                      : '${selected!.label} · ${_fmtMs(selected!.startMs)}–${_fmtMs(selected!.endMs)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _ToolChip(
                icon: Icons.memory_rounded,
                label: 'Media3',
                onPressed: onMedia3,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (selected == null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ToolChip(icon: Icons.perm_media_outlined, label: 'Media', onPressed: onMedia),
                  _ToolChip(icon: Icons.record_voice_over_rounded, label: 'Voice / TTS', onPressed: onAddVoice),
                  _ToolChip(icon: Icons.subtitles_outlined, label: 'Subtitles', onPressed: onAddSubtitles),
                  _ToolChip(icon: Icons.music_note_rounded, label: 'Audio / BGM', onPressed: onAddBgm),
                  _ToolChip(icon: Icons.aspect_ratio_rounded, label: 'Ratio', onPressed: onCycleRatio),
                ],
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...switch (type) {
                    ClipType.video => [
                      _ToolChip(icon: Icons.content_cut_rounded, label: 'Split', onPressed: onSplit),
                      _ToolChip(icon: Icons.crop_rounded, label: 'Trim', onPressed: onTrim),
                      _ToolChip(icon: Icons.speed_rounded, label: 'Speed', onPressed: onSpeed),
                      _ToolChip(
                        icon: isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        label: isMuted ? 'Unmute' : 'Mute',
                        onPressed: onToggleMute,
                        active: isMuted,
                      ),
                      _ToolChip(icon: Icons.swap_horiz_rounded, label: 'Replace', onPressed: onReplace),
                    ],
                    ClipType.subtitle => [
                      _ToolChip(icon: Icons.edit_outlined, label: 'Edit text', onPressed: onEditSubtitle),
                      _ToolChip(icon: Icons.text_format_rounded, label: 'Style', onPressed: onSubtitleStyle),
                      _ToolChip(icon: Icons.text_fields_rounded, label: 'Preset', onPressed: onSubtitlePreset),
                      _ToolChip(icon: Icons.sync_rounded, label: 'Sync to voice', onPressed: onSyncSubtitle),
                    ],
                    ClipType.voiceover => [
                      _ToolChip(icon: Icons.volume_up_rounded, label: 'Volume', onPressed: onVoiceVolume),
                      _ToolChip(icon: Icons.speed_rounded, label: 'Speed', onPressed: onSpeed),
                      _ToolChip(icon: Icons.replay_rounded, label: 'Regenerate TTS', onPressed: onRegenerateTts),
                    ],
                    ClipType.audio => [
                      _ToolChip(
                        icon: isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        label: isMuted ? 'Unmute' : 'Mute',
                        onPressed: onToggleMute,
                        active: isMuted,
                      ),
                    ],
                    _ => [
                      _ToolChip(icon: Icons.edit_outlined, label: 'Edit', onPressed: onEditSubtitle),
                    ],
                  },
                  const _ToolDivider(),
                  _ToolChip(icon: Icons.keyboard_double_arrow_left_rounded, label: 'Earlier', onPressed: onMoveEarlier),
                  _ToolChip(icon: Icons.keyboard_double_arrow_right_rounded, label: 'Later', onPressed: onMoveLater),
                  _ToolChip(icon: Icons.copy_all_rounded, label: 'Duplicate', onPressed: onDuplicate),
                  _ToolChip(icon: Icons.delete_outline_rounded, label: 'Delete', onPressed: onDelete, danger: true),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static IconData _iconFor(ClipType? t) => switch (t) {
    ClipType.video => Icons.movie_creation_outlined,
    ClipType.subtitle => Icons.subtitles_outlined,
    ClipType.voiceover => Icons.record_voice_over_rounded,
    ClipType.audio => Icons.music_note_rounded,
    ClipType.text => Icons.text_fields_rounded,
    _ => Icons.tune_rounded,
  };

  static String _fmtMs(int ms) {
    final s = ms ~/ 1000;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}

/// Compact editor tool button with active/danger states.
class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.icon,
    required this.label,
    this.onPressed,
    this.active = false,
    this.danger = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;
  final bool danger;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = danger
        ? AppColors.danger.withValues(alpha: 0.16)
        : active
            ? AppColors.violet
            : theme.colorScheme.surfaceContainerHighest;
    final fg = (danger || active) ? Colors.white : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Opacity(
        opacity: onPressed == null ? 0.45 : 1,
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: danger
                  ? AppColors.danger.withValues(alpha: 0.55)
                  : active
                      ? AppColors.violetBright.withValues(alpha: 0.65)
                      : Colors.transparent,
            ),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 12,
                vertical: compact ? 6 : 9,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: compact ? 14 : 17, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: compact ? 11 : 12.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolDivider extends StatelessWidget {
  const _ToolDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.only(right: 8),
    color: AppColors.darkOutline.withValues(alpha: 0.6),
  );
}

// ===========================================================================
//  Sheets
// ===========================================================================
class _SubtitlePresets {
  _SubtitlePresets._();

  static const classic = 'Classic';
  static const bold = 'Bold';
  static const neon = 'Neon';
  static const mono = 'Mono';

  static const all = [classic, bold, neon, mono];
}

class _SafeZoneGuide extends StatelessWidget {
  const _SafeZoneGuide();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SafeZonePainter());
}

class _SafeZonePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final insetX = size.width * 0.08;
    final insetY = size.height * 0.12;
    final rect = Rect.fromLTWH(
      insetX,
      insetY,
      size.width - insetX * 2,
      size.height - insetY * 2,
    );
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(10)));
    const dash = 8.0;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash * 2) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
    // Corner ticks.
    canvas.drawLine(
      Offset(insetX, insetY + 12),
      Offset(insetX, insetY),
      paint,
    );
    canvas.drawLine(Offset(insetX, insetY), Offset(insetX + 12, insetY), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ===========================================================================
//  Sheets
// ===========================================================================
class _TrimSheet extends StatefulWidget {
  const _TrimSheet({required this.clip, required this.onApply});

  final TimelineClip clip;
  final void Function(int startMs, int endMs) onApply;

  @override
  State<_TrimSheet> createState() => _TrimSheetState();
}

class _TrimSheetState extends State<_TrimSheet> {
  late RangeValues _range;

  @override
  void initState() {
    super.initState();
    _range = RangeValues(
      widget.clip.startMs.toDouble(),
      widget.clip.endMs.toDouble(),
    );
  }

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
              const Icon(Icons.content_cut_rounded, size: 20),
              const SizedBox(width: 8),
              Text(
                'Trim clip',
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
          const SizedBox(height: 10),
          RangeSlider(
            values: _range,
            min: 0,
            max: 3600000,
            onChanged: (v) => setState(() => _range = v),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                TimeFormat.clock(_range.start.round()),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.electricBlueBright,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                TimeFormat.clock(_range.end.round()),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.electricBlueBright,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: PsButton.primary(
              label: 'Apply trim',
              icon: Icons.check_rounded,
              onPressed: () => widget.onApply(
                _range.start.round(),
                _range.end.round(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedSheet extends StatelessWidget {
  const _SpeedSheet({required this.current, required this.onSelect});

  final double current;
  final ValueChanged<double> onSelect;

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
              const Icon(Icons.speed_rounded, size: 20),
              const SizedBox(width: 8),
              Text(
                'Playback speed',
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
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final s in const [0.5, 1.0, 1.5, 2.0])
                ChoiceChip(
                  label: Text('${s}×'),
                  selected: current == s,
                  onSelected: (_) => onSelect(s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet({required this.clip, required this.onVolume});

  final TimelineClip clip;
  final ValueChanged<double> onVolume;

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> {
  late double _volume = widget.clip.volume;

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
              const Icon(Icons.record_voice_over_rounded, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Voiceover volume',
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
          const SizedBox(height: 6),
          Text(
            widget.clip.label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          Slider(
            value: _volume,
            onChanged: (v) {
              setState(() => _volume = v);
              widget.onVolume(v);
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.volume_down_rounded, size: 16),
              Text(
                '${(_volume * 100).round()}%',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.electricBlueBright,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Icon(Icons.volume_up_rounded, size: 16),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Playback speed and Regenerate TTS live in the toolbar.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubtitleEditSheet extends StatefulWidget {
  const _SubtitleEditSheet({required this.controller, required this.clip});

  final TimelineController controller;
  final TimelineClip clip;

  @override
  State<_SubtitleEditSheet> createState() => _SubtitleEditSheetState();
}

class _SubtitleEditSheetState extends State<_SubtitleEditSheet> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(
      text: widget.clip.payload.isEmpty ? widget.clip.label : widget.clip.payload,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: PsGlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.subtitles_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Edit subtitle',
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
            TextField(
              controller: _text,
              maxLines: 3,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Subtitle text',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: PsButton.primary(
                label: 'Save subtitle',
                icon: Icons.check_rounded,
                onPressed: () {
                  final text = _text.text.trim();
                  widget.controller.addClip(
                    widget.clip.copyWith(payload: text, label: text),
                  );
                  Navigator.of(context).pop();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubtitlePresetSheet extends StatelessWidget {
  const _SubtitlePresetSheet({required this.selected, required this.onSelect});

  final String? selected;
  final ValueChanged<String> onSelect;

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
              const Icon(Icons.text_fields_rounded, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Subtitle style preset',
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
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in _SubtitlePresets.all)
                ChoiceChip(
                  label: Text(preset),
                  selected: selected == preset,
                  onSelected: (_) => onSelect(preset),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'The preset styles preview captions on the video stage.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  Movable subtitle overlay (preview) + style sheet
// ===========================================================================

/// Subtitle appearance used by the live preview overlay. This is a preview
/// style; the encoded burn-in is configured in the Media3 export screen.
class _SubtitleStyleConfig {
  const _SubtitleStyleConfig({
    this.fontFamily = 'Sans',
    this.fontSize = 15,
    this.bold = true,
    this.italic = false,
    this.color = Colors.white,
    this.background = true,
    this.alignment = 1,
  });

  final String fontFamily;
  final double fontSize;
  final bool bold;
  final bool italic;
  final Color color;
  final bool background;

  /// 0 = left, 1 = center, 2 = right.
  final int alignment;

  String? get resolvedFontFamily => switch (fontFamily) {
    'Serif' => 'serif',
    'Mono' => 'monospace',
    _ => null,
  };

  TextAlign get textAlign => switch (alignment) {
    0 => TextAlign.left,
    2 => TextAlign.right,
    _ => TextAlign.center,
  };

  _SubtitleStyleConfig copyWith({
    String? fontFamily,
    double? fontSize,
    bool? bold,
    bool? italic,
    Color? color,
    bool? background,
    int? alignment,
  }) => _SubtitleStyleConfig(
    fontFamily: fontFamily ?? this.fontFamily,
    fontSize: fontSize ?? this.fontSize,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    color: color ?? this.color,
    background: background ?? this.background,
    alignment: alignment ?? this.alignment,
  );
}

/// Draggable, resizable subtitle overlay drawn over the preview. Preview-only:
/// the encoded burn-in path is Media3 `BitmapOverlay` in the Media Engine.
class _MovableSubtitleOverlay extends StatelessWidget {
  const _MovableSubtitleOverlay({
    required this.text,
    required this.offset,
    required this.scale,
    required this.style,
    required this.onMove,
    required this.onScale,
  });

  final String text;
  final Offset offset;
  final double scale;
  final _SubtitleStyleConfig style;
  final ValueChanged<Offset> onMove;
  final ValueChanged<double> onScale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final left = (offset.dx * w).clamp(0.0, w * 0.85);
        final top = (offset.dy * h).clamp(0.0, h * 0.88);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: left,
              top: top,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanUpdate: (d) => onMove(
                  Offset(
                    ((left + d.delta.dx) / w).clamp(0.0, 0.85),
                    ((top + d.delta.dy) / h).clamp(0.0, 0.88),
                  ),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      constraints: BoxConstraints(maxWidth: w * 0.8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: style.background
                          ? BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white24),
                            )
                          : null,
                      child: Text(
                        text,
                        textAlign: style.textAlign,
                        style: TextStyle(
                          color: style.color,
                          fontSize: style.fontSize * scale,
                          fontWeight: style.bold
                              ? FontWeight.w900
                              : FontWeight.w500,
                          fontStyle: style.italic
                              ? FontStyle.italic
                              : FontStyle.normal,
                          fontFamily: style.resolvedFontFamily,
                          shadows: const [
                            Shadow(blurRadius: 5, color: Colors.black),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: -7,
                      bottom: -7,
                      child: GestureDetector(
                        onPanUpdate: (d) => onScale(
                          (scale + d.delta.dx / 120).clamp(0.6, 2.6),
                        ),
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppColors.violet,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white70),
                          ),
                          child: const Icon(
                            Icons.open_in_full_rounded,
                            size: 10,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OverlayToggle extends StatelessWidget {
  const _OverlayToggle({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            enabled ? Icons.subtitles_rounded : Icons.subtitles_off_rounded,
            size: 16,
            color: enabled ? AppColors.aqua : Colors.white54,
          ),
        ),
      ),
    );
  }
}

class _SubtitleStyleSheet extends StatefulWidget {
  const _SubtitleStyleSheet({required this.initial});
  final _SubtitleStyleConfig initial;

  @override
  State<_SubtitleStyleSheet> createState() => _SubtitleStyleSheetState();
}

class _SubtitleStyleSheetState extends State<_SubtitleStyleSheet> {
  late _SubtitleStyleConfig _draft = widget.initial;

  static const _colors = <Color>[
    Colors.white,
    AppColors.amber,
    AppColors.aqua,
    AppColors.pink,
    AppColors.electricBlueBright,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.darkBackgroundAlt,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Subtitle style',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            // Live preview.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: _draft.background
                      ? BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(8),
                        )
                      : null,
                  child: Text(
                    'Subtitle preview',
                    textAlign: _draft.textAlign,
                    style: TextStyle(
                      color: _draft.color,
                      fontSize: _draft.fontSize,
                      fontWeight: _draft.bold
                          ? FontWeight.w900
                          : FontWeight.w500,
                      fontStyle: _draft.italic
                          ? FontStyle.italic
                          : FontStyle.normal,
                      fontFamily: _draft.resolvedFontFamily,
                      shadows: const [
                        Shadow(blurRadius: 5, color: Colors.black),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Font', style: theme.textTheme.labelMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final f in const ['Sans', 'Serif', 'Mono'])
                  ChoiceChip(
                    label: Text(f),
                    selected: _draft.fontFamily == f,
                    onSelected: (_) => setState(
                      () => _draft = _draft.copyWith(fontFamily: f),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('Size ${_draft.fontSize.round()}', style: theme.textTheme.labelMedium),
                Expanded(
                  child: Slider(
                    value: _draft.fontSize,
                    min: 10,
                    max: 30,
                    divisions: 20,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(fontSize: v),
                    ),
                  ),
                ),
                FilterChip(
                  label: const Text('B'),
                  selected: _draft.bold,
                  onSelected: (v) => setState(
                    () => _draft = _draft.copyWith(bold: v),
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('I'),
                  selected: _draft.italic,
                  onSelected: (v) => setState(
                    () => _draft = _draft.copyWith(italic: v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Color', style: theme.textTheme.labelMedium),
                const SizedBox(width: 10),
                for (final c in _colors)
                  GestureDetector(
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(color: c),
                    ),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _draft.color == c ? Colors.white : Colors.white24,
                          width: _draft.color == c ? 2.5 : 1,
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Switch(
                  value: _draft.background,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(background: v),
                  ),
                ),
                const Text('Box', style: TextStyle(fontSize: 12)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Align', style: theme.textTheme.labelMedium),
                const SizedBox(width: 10),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, icon: Icon(Icons.format_align_left_rounded, size: 16)),
                    ButtonSegment(value: 1, icon: Icon(Icons.format_align_center_rounded, size: 16)),
                    ButtonSegment(value: 2, icon: Icon(Icons.format_align_right_rounded, size: 16)),
                  ],
                  selected: {_draft.alignment},
                  onSelectionChanged: (s) => setState(
                    () => _draft = _draft.copyWith(alignment: s.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_draft),
                    child: const Text('Apply style'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
