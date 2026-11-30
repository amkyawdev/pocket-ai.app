import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:pocket_studio/core/model/recap_script.dart';
import 'package:pocket_studio/domain/timeline/timeline.dart';
import 'package:pocket_studio/domain/timeline/timeline_editor.dart';

/// Snapshot-based undo/redo stack.
class UndoStack<T> {
  final List<T> _undo = [];
  final List<T> _redo = [];

  void push(T state) => _undo.add(state);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  T? undo() {
    if (_undo.isEmpty) return null;
    final state = _undo.removeLast();
    _redo.add(state);
    return state;
  }

  T? redo() {
    if (_redo.isEmpty) return null;
    final state = _redo.removeLast();
    _undo.add(state);
    return state;
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }
}

/// Drives the manual editing studio: timeline model, playhead, playback
/// simulation, selection and undo/redo. Feasible MVP actions only —
/// controls the UI does not truly implement are not exposed as enabled.
class TimelineController extends ChangeNotifier {
  TimelineController({TimelineModel? initial})
    : _model = initial ?? const TimelineModel(tracks: [], durationMs: 30000) {
    _makeInitialUndoable = true;
  }

  TimelineModel _model;
  int _playheadMs = 0;
  bool _isPlaying = false;
  bool _speedActive = false;
  double _speed = 1.0;
  String? _selectedClipId;
  final UndoStack<TimelineModel> _undo = UndoStack<TimelineModel>();
  bool _makeInitialUndoable = false;
  Timer? _ticker;

  TimelineModel get model => _model;
  int get playheadMs => _playheadMs;
  bool get isPlaying => _isPlaying;
  bool get speedActive => _speedActive;
  double get speed => _speed;
  String? get selectedClipId => _selectedClipId;

  TimelineClip? get selectedClip =>
      _selectedClipId == null ? null : _model.clipById(_selectedClipId!);

  bool get canUndo => _undo.canUndo;
  bool get canRedo => _undo.canRedo;

  void _commit(TimelineModel next) {
    if (_makeInitialUndoable) _undo.push(_model);
    _makeInitialUndoable = true;
    _model = next;
    notifyListeners();
  }

  int get durationMs => _model.durationMs;

  // ---- Playback -----------------------------------------------------------
  void togglePlay() => _isPlaying ? pause() : play();

  void play() {
    if (_model.durationMs <= 0) return;
    _isPlaying = true;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _playheadMs += 100;
      if (_playheadMs >= durationMs) {
        _playheadMs = durationMs;
        pause();
      }
      notifyListeners();
    });
    notifyListeners();
  }

  void pause() {
    _isPlaying = false;
    _ticker?.cancel();
    notifyListeners();
  }

  void seek(int ms) {
    _playheadMs = ms.clamp(0, durationMs);
    notifyListeners();
  }

  // ---- Editing ------------------------------------------------------------
  void addClip(TimelineClip clip) =>
      _commit(TimelineEditor.addClip(_model, clip));

  void deleteSelected() {
    final id = _selectedClipId;
    if (id == null) return;
    _commit(TimelineEditor.removeClip(_model, id));
    _selectedClipId = null;
  }

  void splitAtPlayhead() {
    final id = _selectedClipId ?? _clipAtPlayhead()?.id;
    if (id == null) return;
    final result = TimelineEditor.splitClip(_model, id, _playheadMs);
    if (result.right == null) return;
    _commit(result.model);
    _selectedClipId = result.right!.id;
  }

  void trimSelected({required int startMs, required int endMs}) {
    final id = _selectedClipId;
    if (id == null) return;
    final next = TimelineEditor.trimClip(
      _model,
      id,
      startMs: startMs,
      endMs: endMs,
    );
    if (next == _model) return;
    _commit(next);
  }

  void moveSelectedTo(int newStartMs) {
    final id = _selectedClipId;
    if (id == null) return;
    _commit(TimelineEditor.moveClip(_model, id, newStartMs));
  }

  /// Nudges the selected clip by [deltaMs] (clamped at 0). Used by the
  /// reorder/earlier-later editor tools.
  void moveSelectedBy(int deltaMs) {
    final clip = selectedClip;
    if (clip == null) return;
    final next = clip.startMs + deltaMs;
    if (next < 0 || next == clip.startMs) return;
    _commit(TimelineEditor.moveClip(_model, clip.id, next));
  }

  /// Duplicates the selected clip immediately after itself and selects the copy.
  void duplicateSelected() {
    final clip = selectedClip;
    if (clip == null) return;
    final copy = clip
        .withId('${clip.id}_dup_${DateTime.now().microsecondsSinceEpoch}')
        .copyWith(startMs: clip.endMs);
    _commit(TimelineEditor.addClip(_model, copy));
    _selectedClipId = copy.id;
    notifyListeners();
  }

  void applyFilter(String filter) {
    final id = _selectedClipId;
    if (id == null) return;
    _commit(TimelineEditor.applyFilter(_model, id, filter));
  }

  /// Sets a clip's volume (0..1). 0 = muted.
  void setClipVolume(String id, double volume) {
    final clip = _model.clipById(id);
    if (clip == null) return;
    _commit(_model.upsert(clip.copyWith(volume: volume.clamp(0.0, 1.0))));
  }

  /// Applies a style/preset name (e.g. subtitle preset) to a clip.
  void setClipStyle(String id, String style) {
    final clip = _model.clipById(id);
    if (clip == null) return;
    _commit(_model.upsert(clip.copyWith(style: style)));
  }

  /// Replaces every clip on [type]'s track with [clips] in a single undo step
  /// (used when applying imported SRT cues to the subtitle track).
  void replaceTrackClips(ClipType type, List<TimelineClip> clips) {
    final tracks = <TimelineTrack>[
      for (final t in _model.tracks)
        if (t.type == type) t.withClips(clips) else t,
    ];
    if (!tracks.any((t) => t.type == type)) {
      tracks.add(TimelineTrack(type: type, clips: clips));
    }
    _commit(_model.withTracks(tracks));
  }

  void select(String? clipId) {
    if (_selectedClipId == clipId) return;
    _selectedClipId = clipId;
    notifyListeners();
  }

  TimelineClip? _clipAtPlayhead() {
    for (final c in _model.allClips()) {
      if (_playheadMs >= c.startMs && _playheadMs <= c.endMs) return c;
    }
    return null;
  }

  void setSpeed(double value) {
    _speed = value;
    _speedActive = value != 1.0;
    notifyListeners();
  }

  void undo() {
    final previous = _undo.undo();
    if (previous == null) return;
    _model = previous;
    notifyListeners();
  }

  void redo() {
    final next = _undo.redo();
    if (next == null) return;
    _model = next;
    notifyListeners();
  }

  /// Seeds an editor session from a parsed recap script (scenes become
  /// video + text + subtitle clips).
  void loadFromScript(RecapScript script) {
    _speed = 1.0;
    _speedActive = false;
    _playheadMs = 0;
    _selectedClipId = null;
    _undo.clear();
    var model = const TimelineModel(tracks: [], durationMs: 0);
    var seed = 0;
    for (final scene in script.scenes) {
      seed++;
      model = model
          .upsert(
            TimelineClip(
              id: 'video_$seed',
              type: ClipType.video,
              label: scene.title.isNotEmpty ? scene.title : 'Scene $seed',
              startMs: scene.startMs,
              durationMs: scene.durationMs,
              colorSeed: seed,
            ),
          )
          .upsert(
            TimelineClip(
              id: 'text_$seed',
              type: ClipType.text,
              label: scene.visuals,
              startMs: scene.startMs,
              durationMs: scene.durationMs,
              payload: scene.visuals,
              colorSeed: seed,
            ),
          )
          .upsert(
            TimelineClip(
              id: 'subtitle_$seed',
              type: ClipType.subtitle,
              label: scene.subtitle,
              startMs: scene.startMs,
              durationMs: scene.durationMs,
              payload: scene.subtitle,
              colorSeed: seed,
            ),
          );
    }
    if (script.narration != null) {
      model = model.upsert(
        TimelineClip(
          id: 'voiceover_1',
          type: ClipType.voiceover,
          label: 'Narration (${script.language})',
          startMs: 0,
          durationMs: script.totalDurationMs,
        ),
      );
    }
    _model = model;
    _makeInitialUndoable = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
