/// A recap project: source + status + derived assets.
class Project {
  const Project({
    required this.id,
    required this.title,
    this.source,
    this.sourceType,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.durationSec,
    this.progress,
    this.language,
    this.modelId,
    this.outputPath,
  });

  final String id;
  final String title;

  /// URL or local file path of the source material.
  final String? source;
  final String? sourceType; // youtube | tiktok | video | image | transcript

  final String
  status; // draft | generating | ready | error | rendering | exported
  final DateTime createdAt;
  final DateTime updatedAt;
  final double? durationSec;
  final double? progress;
  final String? language;
  final String? modelId;
  final String? outputPath;

  bool get isReady => status == 'ready' || status == 'exported';

  Project copyWith({
    String? title,
    String? source,
    String? sourceType,
    String? status,
    DateTime? updatedAt,
    double? durationSec,
    double? progress,
    String? language,
    String? modelId,
    String? outputPath,
  }) => Project(
    id: id,
    title: title ?? this.title,
    source: source ?? this.source,
    sourceType: sourceType ?? this.sourceType,
    status: status ?? this.status,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    durationSec: durationSec ?? this.durationSec,
    progress: progress ?? this.progress,
    language: language ?? this.language,
    modelId: modelId ?? this.modelId,
    outputPath: outputPath ?? this.outputPath,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'source': source,
    'sourceType': sourceType,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'durationSec': durationSec,
    'progress': progress,
    'language': language,
    'modelId': modelId,
    'outputPath': outputPath,
  };

  static Project fromJson(Map<String, dynamic> json) => Project(
    id: json['id'] as String,
    title: json['title'] as String,
    source: json['source'] as String?,
    sourceType: json['sourceType'] as String?,
    status: json['status'] as String? ?? 'ready',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt:
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    durationSec: (json['durationSec'] as num?)?.toDouble(),
    progress: (json['progress'] as num?)?.toDouble(),
    language: json['language'] as String?,
    modelId: json['modelId'] as String?,
    outputPath: json['outputPath'] as String?,
  );
}
