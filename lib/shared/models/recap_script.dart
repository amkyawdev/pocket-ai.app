/// One beat of a generated recap script.
class RecapScene {
  const RecapScene({
    required this.index,
    required this.title,
    required this.visuals,
    required this.narration,
    required this.subtitle,
    required this.startMs,
    required this.durationMs,
  });

  final int index;
  final String title;
  final String visuals;
  final String narration;
  final String subtitle;
  final int startMs;
  final int durationMs;

  RecapScene copyWith({
    String? title,
    String? visuals,
    String? narration,
    String? subtitle,
  }) => RecapScene(
    index: index,
    title: title ?? this.title,
    visuals: visuals ?? this.visuals,
    narration: narration ?? this.narration,
    subtitle: subtitle ?? this.subtitle,
    startMs: startMs,
    durationMs: durationMs,
  );

  Map<String, dynamic> toJson() => {
    'index': index,
    'title': title,
    'visuals': visuals,
    'narration': narration,
    'subtitle': subtitle,
    'startMs': startMs,
    'durationMs': durationMs,
  };

  static RecapScene fromJson(Map<String, dynamic> json) => RecapScene(
    index: json['index'] as int,
    title: json['title'] as String,
    visuals: json['visuals'] as String? ?? '',
    narration: json['narration'] as String? ?? '',
    subtitle: json['subtitle'] as String? ?? '',
    startMs: json['startMs'] as int? ?? 0,
    durationMs: json['durationMs'] as int? ?? 3000,
  );
}

/// The full recap script produced by the recap pipeline.
class RecapScript {
  const RecapScript({
    required this.id,
    required this.title,
    required this.language,
    required this.scenes,
    this.modelId,
    this.narration,
    this.generatedAt,
  });

  final String id;
  final String title;
  final String language;
  final List<RecapScene> scenes;
  final String? modelId;

  /// Concatenated narration/voiceover text.
  final String? narration;
  final DateTime? generatedAt;

  int get totalDurationMs =>
      scenes.isEmpty ? 0 : (scenes.last.startMs + scenes.last.durationMs);

  RecapScript copyWith({
    String? title,
    String? language,
    List<RecapScene>? scenes,
    String? modelId,
    String? narration,
  }) => RecapScript(
    id: id,
    title: title ?? this.title,
    language: language ?? this.language,
    scenes: scenes ?? this.scenes,
    modelId: modelId ?? this.modelId,
    narration: narration ?? this.narration,
    generatedAt: generatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'language': language,
    'scenes': scenes.map((s) => s.toJson()).toList(),
    'modelId': modelId,
    'narration': narration,
    'generatedAt': generatedAt?.toIso8601String(),
  };

  static RecapScript fromJson(Map<String, dynamic> json) => RecapScript(
    id: json['id'] as String,
    title: json['title'] as String,
    language: json['language'] as String? ?? 'en',
    scenes: (json['scenes'] as List<dynamic>? ?? [])
        .map((e) => RecapScene.fromJson(e as Map<String, dynamic>))
        .toList(),
    modelId: json['modelId'] as String?,
    narration: json['narration'] as String?,
    generatedAt: DateTime.tryParse(json['generatedAt'] as String? ?? ''),
  );
}
