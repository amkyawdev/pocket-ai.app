import 'package:pocket_studio/domain/timeline/timeline.dart';

/// Pure, unit-tested timeline operations. Each returns a new [TimelineModel]
/// (and optionally a created clip) without mutating the input.
class TimelineEditor {
  TimelineEditor._();

  static TimelineModel removeClip(TimelineModel model, String clipId) {
    final updated = <TimelineTrack>[];
    for (final track in model.tracks) {
      updated.add(
        track.withClips(track.clips.where((c) => c.id != clipId).toList()),
      );
    }
    return model.withTracks(updated);
  }

  /// Splits [clipId] at [atMs]. Returns the new model plus the right-side clip
  /// (the left-side keeps the original id). No-op if [atMs] is outside the clip.
  static ({TimelineModel model, TimelineClip? right}) splitClip(
    TimelineModel model,
    String clipId,
    int atMs,
  ) {
    final clip = model.clipById(clipId);
    if (clip == null) return (model: model, right: null);
    if (atMs <= clip.startMs || atMs >= clip.endMs) {
      return (model: model, right: null);
    }
    final left = clip.copyWith(durationMs: atMs - clip.startMs);
    final right = clip
        .withId('${clip.id}_s')
        .copyWith(startMs: atMs, durationMs: clip.endMs - atMs);
    var updated = model.upsert(left);
    updated = updated.upsert(right);
    return (model: updated, right: right);
  }

  static TimelineModel trimClip(
    TimelineModel model,
    String clipId, {
    required int startMs,
    required int endMs,
  }) {
    final clip = model.clipById(clipId);
    if (clip == null) return model;
    if (endMs <= startMs || startMs < 0) return model;
    return model.upsert(
      clip.copyWith(startMs: startMs, durationMs: endMs - startMs),
    );
  }

  /// Nudges a clip to [newStartMs] (keeps duration).
  static TimelineModel moveClip(
    TimelineModel model,
    String clipId,
    int newStartMs,
  ) {
    final clip = model.clipById(clipId);
    if (clip == null || newStartMs < 0) return model;
    return model.upsert(clip.copyWith(startMs: newStartMs));
  }

  static TimelineModel applyFilter(
    TimelineModel model,
    String clipId,
    String filter,
  ) {
    final clip = model.clipById(clipId);
    if (clip == null) return model;
    return model.upsert(clip.copyWith(filter: filter));
  }

  static TimelineModel addClip(TimelineModel model, TimelineClip clip) {
    return model.upsert(clip);
  }
}
