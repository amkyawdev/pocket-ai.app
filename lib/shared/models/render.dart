import 'package:flutter/foundation.dart';

/// Output aspect ratios supported by the renderer.
class Ratios {
  Ratios._();

  static const portrait = '9:16';
  static const landscape = '16:9';
  static const square = '1:1';
  static const fourFive = '4:5';

  static const all = [portrait, landscape, square, fourFive];

  /// Returns `width x height` for the given ratio at resolution level.
  ///
  /// `short` is the shorter edge (width for 9:16 and 4:5, height for 16:9),
  /// so 720p/1080p/4K map to 720×1280, 1080×1920, 720×1280, etc.
  static ({int width, int height}) dimensions(String ratio, String quality) {
    final short = switch (quality) {
      '720p' => 720,
      '1080p' => 1080,
      '4K' => 2160,
      _ => 1080,
    };
    return switch (ratio) {
      portrait => (width: short, height: short * 16 ~/ 9),
      landscape => (width: short * 16 ~/ 9, height: short),
      square => (width: short, height: short),
      fourFive => (width: short, height: short * 5 ~/ 4),
      _ => (width: short, height: short * 16 ~/ 9),
    };
  }
}

/// User-selected render settings.
@immutable
class RenderPreset {
  const RenderPreset({
    this.ratio = Ratios.portrait,
    this.quality = '1080p',
    this.fps = 30,
    this.language = 'en',
    this.includeLogo = false,
    this.subtitleStyle = 'bordered',
    this.voice = '',
    this.speed = 1.0,
    this.encodePreset = 'balanced',
    this.subtitleBurnIn = false,
  });

  final String ratio;
  final String quality;
  final int fps;
  final String language;
  final bool includeLogo;
  final String subtitleStyle;
  final String voice;
  final double speed;

  /// Speed/quality trade-off: 'fast' | 'balanced' | 'high'.
  final String encodePreset;

  /// Burn subtitles into the video (vs. exporting a separate .srt).
  final bool subtitleBurnIn;

  ({int width, int height}) get dimensions => Ratios.dimensions(ratio, quality);

  String get resolutionLabel => '${dimensions.width}×${dimensions.height}';

  RenderPreset copyWith({
    String? ratio,
    String? quality,
    int? fps,
    String? language,
    bool? includeLogo,
    String? subtitleStyle,
    String? voice,
    double? speed,
    String? encodePreset,
    bool? subtitleBurnIn,
  }) => RenderPreset(
    ratio: ratio ?? this.ratio,
    quality: quality ?? this.quality,
    fps: fps ?? this.fps,
    language: language ?? this.language,
    includeLogo: includeLogo ?? this.includeLogo,
    subtitleStyle: subtitleStyle ?? this.subtitleStyle,
    voice: voice ?? this.voice,
    speed: speed ?? this.speed,
    encodePreset: encodePreset ?? this.encodePreset,
    subtitleBurnIn: subtitleBurnIn ?? this.subtitleBurnIn,
  );

  Map<String, dynamic> toJson() => {
    'ratio': ratio,
    'quality': quality,
    'fps': fps,
    'language': language,
    'includeLogo': includeLogo,
    'subtitleStyle': subtitleStyle,
    'voice': voice,
    'speed': speed,
    'encodePreset': encodePreset,
    'subtitleBurnIn': subtitleBurnIn,
  };

  static RenderPreset fromJson(Map<String, dynamic> json) => RenderPreset(
    ratio: json['ratio'] as String? ?? Ratios.portrait,
    quality: json['quality'] as String? ?? '1080p',
    fps: json['fps'] as int? ?? 30,
    language: json['language'] as String? ?? 'en',
    includeLogo: json['includeLogo'] as bool? ?? false,
    subtitleStyle: json['subtitleStyle'] as String? ?? 'bordered',
    voice: json['voice'] as String? ?? '',
    speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
    encodePreset: json['encodePreset'] as String? ?? 'balanced',
    subtitleBurnIn: json['subtitleBurnIn'] as bool? ?? false,
  );
}

/// A render job — the pipeline state machine.
class RenderJob {
  const RenderJob({
    required this.id,
    required this.projectId,
    required this.title,
    required this.preset,
    this.status = RenderStatus.idle,
    this.progress = 0,
    this.outputPath,
    this.error,
    this.createdAt,
  });

  final String id;
  final String projectId;
  final String title;
  final RenderPreset preset;
  final String status;
  final double progress;
  final String? outputPath;
  final String? error;
  final DateTime? createdAt;

  bool get isRunning => status == RenderStatus.running;

  RenderJob copyWith({
    String? status,
    double? progress,
    String? outputPath,
    String? error,
  }) => RenderJob(
    id: id,
    projectId: projectId,
    title: title,
    preset: preset,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    outputPath: outputPath ?? this.outputPath,
    error: error ?? this.error,
    createdAt: createdAt,
  );
}

class RenderStatus {
  RenderStatus._();
  static const idle = 'idle';
  static const running = 'running';
  static const done = 'done';
  static const error = 'error';
  static const cancelled = 'cancelled';
}
