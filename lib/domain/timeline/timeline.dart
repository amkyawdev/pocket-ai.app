import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Clip kinds on the timeline.
enum ClipType { video, text, audio, voiceover, subtitle }

/// Positioned media item on a track.
class TimelineClip {
  const TimelineClip({
    required this.id,
    required this.type,
    required this.label,
    required this.startMs,
    required this.durationMs,
    this.payload = '',
    this.filter = '',
    this.colorSeed = 0,
    this.volume = 1.0,
    this.style = '',
  });

  final String id;
  final ClipType type;
  final String label;
  final int startMs;
  final int durationMs;

  /// Free-form content: text for text/subtitle clips, file path for media.
  final String payload;

  /// Effect name applied to this clip ('' = none).
  final String filter;

  /// Deterministic hue index for placeholder thumbnails.
  final int colorSeed;

  /// Per-clip volume (0..1). Mute sets this to 0.
  final double volume;

  /// Style/preset name (e.g. subtitle preset, '' = default).
  final String style;

  bool get isMuted => volume <= 0.001;

  int get endMs => startMs + durationMs;

  TimelineClip copyWith({
    String? label,
    int? startMs,
    int? durationMs,
    String? payload,
    String? filter,
    double? volume,
    String? style,
  }) => TimelineClip(
    id: id,
    type: type,
    label: label ?? this.label,
    startMs: startMs ?? this.startMs,
    durationMs: durationMs ?? this.durationMs,
    payload: payload ?? this.payload,
    filter: filter ?? this.filter,
    colorSeed: colorSeed,
    volume: volume ?? this.volume,
    style: style ?? this.style,
  );

  TimelineClip withId(String newId) => TimelineClip(
    id: newId,
    type: type,
    label: label,
    startMs: startMs,
    durationMs: durationMs,
    payload: payload,
    filter: filter,
    colorSeed: colorSeed,
    volume: volume,
    style: style,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'label': label,
    'startMs': startMs,
    'durationMs': durationMs,
    'payload': payload,
    'filter': filter,
    'colorSeed': colorSeed,
    'volume': volume,
    'style': style,
  };

  static TimelineClip fromJson(Map<String, dynamic> json) => TimelineClip(
    id: json['id'] as String? ?? '',
    type: ClipType.values.firstWhere(
      (t) => t.name == json['type'],
      orElse: () => ClipType.video,
    ),
    label: json['label'] as String? ?? '',
    startMs: json['startMs'] as int? ?? 0,
    durationMs: json['durationMs'] as int? ?? 0,
    payload: json['payload'] as String? ?? '',
    filter: json['filter'] as String? ?? '',
    colorSeed: json['colorSeed'] as int? ?? 0,
    volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
    style: json['style'] as String? ?? '',
  );
}

/// A row in the editor: one media kind, a list of clips sorted by start time.
class TimelineTrack {
  const TimelineTrack({required this.type, required this.clips});

  final ClipType type;
  final List<TimelineClip> clips;

  String get label => switch (type) {
    ClipType.video => 'Video',
    ClipType.text => 'Text',
    ClipType.audio => 'Audio',
    ClipType.voiceover => 'Voiceover',
    ClipType.subtitle => 'Subtitles',
  };

  TimelineTrack withClips(List<TimelineClip> newClips) =>
      TimelineTrack(type: type, clips: newClips);
}

/// Immutable snapshot of a project timeline. Mutations produce new instances.
@immutable
class TimelineModel {
  const TimelineModel({required this.tracks, this.durationMs = 0});

  final List<TimelineTrack> tracks;

  /// Total project duration in milliseconds.
  final int durationMs;

  static const _order = [
    ClipType.video,
    ClipType.text,
    ClipType.audio,
    ClipType.voiceover,
    ClipType.subtitle,
  ];

  TimelineModel withTracks(List<TimelineTrack> newTracks, {int? duration}) {
    final sorted = <TimelineTrack>[
      for (final type in _order)
        if (newTracks.any((t) => t.type == type))
          newTracks.firstWhere((t) => t.type == type),
    ];
    return TimelineModel(
      tracks: sorted,
      durationMs: duration ?? _computedDuration(sorted),
    );
  }

  int _computedDuration(List<TimelineTrack> ts) {
    var end = durationMs;
    for (final track in ts) {
      for (final clip in track.clips) {
        end = math.max(end, clip.endMs);
      }
    }
    return end;
  }

  List<TimelineClip> allClips() => [for (final t in tracks) ...t.clips];

  TimelineClip? clipById(String id) {
    for (final t in tracks) {
      for (final c in t.clips) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  /// Adds or updates [clip] on its track.
  TimelineModel upsert(TimelineClip clip) {
    final updated = <TimelineTrack>[];
    var found = false;
    for (final track in tracks) {
      if (track.type == clip.type) {
        found = true;
        var clips = track.clips.where((c) => c.id != clip.id).toList();
        clips = [...clips, clip];
        clips.sort((a, b) => a.startMs.compareTo(b.startMs));
        updated.add(track.withClips(clips));
      } else {
        updated.add(track);
      }
    }
    if (!found) {
      updated.add(TimelineTrack(type: clip.type, clips: [clip]));
    }
    return withTracks(updated);
  }
}

/// All supported visual effects. [TimelineClip.filter] holds one of these.
class ClipEffects {
  ClipEffects._();

  static const none = 'none';
  static const mono = 'Mono';
  static const cool = 'Cool';
  static const warm = 'Warm';
  static const vintage = 'Vintage';
  static const vivid = 'Vivid';

  static const all = [none, mono, cool, warm, vintage, vivid];
}
