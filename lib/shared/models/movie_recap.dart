/// Models for the Automatic Movie Recap engine (movie-recap module).
library;

import 'recap_script.dart';

/// A movie recap project persisted on-device.
class MovieRecapProject {
  const MovieRecapProject({
    required this.id,
    required this.title,
    this.sourcePath,
    this.sourceName,
    this.transcript,
    this.status =
        'draft', // draft | imported | analyzed | scripted | rendered | exported
    this.createdAt,
    this.updatedAt,
    this.media,
    this.analysis,
    this.script,
    this.subtitleLanguage = 'en',
    this.effects = const [],
    this.jobs = const [],
  });

  final String id;
  final String title;
  final String? sourcePath;
  final String? sourceName;
  final String? transcript;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final VideoMediaInfo? media;
  final MovieAnalysis? analysis;
  final RecapScript? script;
  final String subtitleLanguage;
  final List<String> effects;
  final List<PersistedJob> jobs;

  MovieRecapProject copyWith({
    String? title,
    String? sourcePath,
    String? sourceName,
    String? transcript,
    String? status,
    DateTime? updatedAt,
    VideoMediaInfo? media,
    bool clearMedia = false,
    MovieAnalysis? analysis,
    bool clearAnalysis = false,
    RecapScript? script,
    bool clearScript = false,
    String? subtitleLanguage,
    List<String>? effects,
    List<PersistedJob>? jobs,
  }) => MovieRecapProject(
    id: id,
    title: title ?? this.title,
    sourcePath: sourcePath ?? this.sourcePath,
    sourceName: sourceName ?? this.sourceName,
    transcript: transcript ?? this.transcript,
    status: status ?? this.status,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    media: clearMedia ? null : (media ?? this.media),
    analysis: clearAnalysis ? null : (analysis ?? this.analysis),
    script: clearScript ? null : (script ?? this.script),
    subtitleLanguage: subtitleLanguage ?? this.subtitleLanguage,
    effects: effects ?? this.effects,
    jobs: jobs ?? this.jobs,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'sourcePath': sourcePath,
    'sourceName': sourceName,
    'transcript': transcript,
    'status': status,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'media': media?.toJson(),
    'analysis': analysis?.toJson(),
    'script': script?.toJson(),
    'subtitleLanguage': subtitleLanguage,
    'effects': effects,
    'jobs': jobs.map((j) => j.toJson()).toList(),
  };

  static MovieRecapProject fromJson(Map<String, dynamic> json) =>
      MovieRecapProject(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Untitled',
        sourcePath: json['sourcePath'] as String?,
        sourceName: json['sourceName'] as String?,
        transcript: json['transcript'] as String?,
        status: json['status'] as String? ?? 'draft',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
        media: json['media'] is Map<String, dynamic>
            ? VideoMediaInfo.fromJson(json['media'])
            : null,
        analysis: json['analysis'] is Map<String, dynamic>
            ? MovieAnalysis.fromJson(json['analysis'])
            : null,
        script: json['script'] is Map<String, dynamic>
            ? RecapScript.fromJson(json['script'])
            : null,
        subtitleLanguage: json['subtitleLanguage'] as String? ?? 'en',
        effects: (json['effects'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        jobs: (json['jobs'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(PersistedJob.fromJson)
            .toList(),
      );
}

/// Metadata probed from a local media file.
class VideoMediaInfo {
  const VideoMediaInfo({
    required this.durationMs,
    required this.width,
    required this.height,
    this.codec,
    this.container = '',
    this.probeNote,
  });

  final int durationMs;
  final int width;
  final int height;
  final String? codec;
  final String container;
  final String? probeNote;

  bool get probedOk => durationMs > 0 && width > 0 && height > 0;

  Map<String, dynamic> toJson() => {
    'durationMs': durationMs,
    'width': width,
    'height': height,
    'codec': codec,
    'container': container,
    'probeNote': probeNote,
  };

  static VideoMediaInfo fromJson(Map<String, dynamic> json) => VideoMediaInfo(
    durationMs: json['durationMs'] as int? ?? 0,
    width: json['width'] as int? ?? 0,
    height: json['height'] as int? ?? 0,
    codec: json['codec'] as String?,
    container: json['container'] as String? ?? '',
    probeNote: json['probeNote'] as String?,
  );
}

/// One scene/shot on the recap timeline.
class SceneSegment {
  const SceneSegment({
    required this.startMs,
    required this.endMs,
    this.title = '',
    this.kind = 'shot',
    this.selected = true,
    this.score = 0,
  });

  final int startMs;
  final int endMs;
  final String title;
  final String kind; // shot | action | dialogue | climax | empty
  final bool selected;
  final double score;

  int get durationMs => endMs - startMs;

  SceneSegment copyWith({
    String? title,
    String? kind,
    bool? selected,
    double? score,
  }) => SceneSegment(
    startMs: startMs,
    endMs: endMs,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    selected: selected ?? this.selected,
    score: score ?? this.score,
  );

  Map<String, dynamic> toJson() => {
    'startMs': startMs,
    'endMs': endMs,
    'title': title,
    'kind': kind,
    'selected': selected,
    'score': score,
  };

  static SceneSegment fromJson(Map<String, dynamic> json) => SceneSegment(
    startMs: json['startMs'] as int? ?? 0,
    endMs: json['endMs'] as int? ?? 0,
    title: json['title'] as String? ?? '',
    kind: json['kind'] as String? ?? 'shot',
    selected: json['selected'] as bool? ?? true,
    score: (json['score'] as num?)?.toDouble() ?? 0,
  );
}

/// Result of the movie analysis stage (scene boundaries + classification).
class MovieAnalysis {
  const MovieAnalysis({
    required this.sourceDurationMs,
    required this.segments,
    this.method = '',
    this.notes = const [],
  });

  final int sourceDurationMs;
  final List<SceneSegment> segments;
  final String method;
  final List<String> notes;

  int get selectedCount => segments.where((s) => s.selected).length;
  int get totalSelectedMs =>
      segments.where((s) => s.selected).fold(0, (a, s) => a + s.durationMs);

  MovieAnalysis copyWith({
    int? sourceDurationMs,
    List<SceneSegment>? segments,
    String? method,
    List<String>? notes,
  }) => MovieAnalysis(
    sourceDurationMs: sourceDurationMs ?? this.sourceDurationMs,
    segments: segments ?? this.segments,
    method: method ?? this.method,
    notes: notes ?? this.notes,
  );

  Map<String, dynamic> toJson() => {
    'sourceDurationMs': sourceDurationMs,
    'segments': segments.map((s) => s.toJson()).toList(),
    'method': method,
    'notes': notes,
  };

  static MovieAnalysis fromJson(Map<String, dynamic> json) => MovieAnalysis(
    sourceDurationMs: json['sourceDurationMs'] as int? ?? 0,
    segments: (json['segments'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SceneSegment.fromJson)
        .toList(),
    method: json['method'] as String? ?? '',
    notes: (json['notes'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList(),
  );
}

/// A persisted processing job (history + export records).
class PersistedJob {
  const PersistedJob({
    required this.id,
    required this.projectId,
    required this.name,
    required this.stage,
    required this.status,
    required this.createdAt,
    this.progress = 0,
    this.error,
    this.outputPath,
  });

  final String id;
  final String projectId;
  final String name;
  final String stage;
  final String status; // queued | running | done | error | cancelled
  final double progress;
  final String? error;
  final String? outputPath;
  final DateTime createdAt;

  bool get isDone => status == 'done';

  Map<String, dynamic> toJson() => {
    'id': id,
    'projectId': projectId,
    'name': name,
    'stage': stage,
    'status': status,
    'progress': progress,
    'error': error,
    'outputPath': outputPath,
    'createdAt': createdAt.toIso8601String(),
  };

  static PersistedJob fromJson(Map<String, dynamic> json) => PersistedJob(
    id: json['id'] as String,
    projectId: json['projectId'] as String? ?? '',
    name: json['name'] as String? ?? 'Job',
    stage: json['stage'] as String? ?? '',
    status: json['status'] as String? ?? 'queued',
    progress: (json['progress'] as num?)?.toDouble() ?? 0,
    error: json['error'] as String?,
    outputPath: json['outputPath'] as String?,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Motion effect presets offered by the Effects screen.
class MotionEffectPreset {
  const MotionEffectPreset(
    this.id,
    this.label,
    this.category,
    this.description,
  );

  final String id;
  final String label;
  final String category; // zoom | pan | speed | flash | grade | typography
  final String description;

  static const all = [
    MotionEffectPreset(
      'zoom_in',
      'Cinematic zoom-in',
      'zoom',
      'Slow push into the subject over a scene.',
    ),
    MotionEffectPreset(
      'zoom_out',
      'Zoom-out reveal',
      'zoom',
      'Pull back to reveal context.',
    ),
    MotionEffectPreset('pan', 'Pan', 'pan', 'Horizontal pan across the frame.'),
    MotionEffectPreset('shake', 'Shake', 'pan', 'Short handheld shake.'),
    MotionEffectPreset(
      'speed_ramp',
      'Speed ramp',
      'speed',
      'Accelerate up to a beat, then hold.',
    ),
    MotionEffectPreset(
      'flash',
      'Flash transition',
      'flash',
      'White flash used as a hard cut.',
    ),
    MotionEffectPreset('glitch', 'Glitch', 'flash', 'RGB-split glitch burst.'),
    MotionEffectPreset(
      'grain',
      'Film grain',
      'grade',
      'Subtle animated grain.',
    ),
    MotionEffectPreset('vignette', 'Vignette', 'grade', 'Darkened corners.'),
    MotionEffectPreset(
      'color_grade',
      'Color grade',
      'grade',
      'Cinematic tonal look.',
    ),
    MotionEffectPreset(
      'light_leak',
      'Light leak',
      'grade',
      'Warm light bleed.',
    ),
    MotionEffectPreset(
      'animated_text',
      'Animated typography',
      'typography',
      'Title cards with motion presets.',
    ),
  ];

  static MotionEffectPreset byId(String id) =>
      all.firstWhere((e) => e.id == id, orElse: () => all.first);
}
