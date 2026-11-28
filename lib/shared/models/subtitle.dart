/// A single subtitle cue.
class SubtitleCue {
  const SubtitleCue({
    required this.index,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.translation,
  });

  final int index;
  final int startMs;
  final int endMs;
  final String text;

  /// Machine-translated text (shown alongside the original when present).
  final String? translation;

  int get durationMs => endMs - startMs;

  SubtitleCue copyWith({
    int? index,
    int? startMs,
    int? endMs,
    String? text,
    String? translation,
  }) => SubtitleCue(
    index: index ?? this.index,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    text: text ?? this.text,
    translation: translation ?? this.translation,
  );

  Map<String, dynamic> toJson() => {
    'index': index,
    'startMs': startMs,
    'endMs': endMs,
    'text': text,
    'translation': translation,
  };

  static SubtitleCue fromJson(Map<String, dynamic> json) => SubtitleCue(
    index: json['index'] as int? ?? 0,
    startMs: json['startMs'] as int? ?? 0,
    endMs: json['endMs'] as int? ?? 0,
    text: json['text'] as String? ?? '',
    translation: json['translation'] as String?,
  );
}

/// A collection of cues plus import metadata.
class SubtitleDocument {
  const SubtitleDocument({
    required this.cues,
    this.sourcePath,
    this.language = 'en',
    this.title = 'Subtitles',
  });

  final List<SubtitleCue> cues;
  final String? sourcePath;
  final String language;
  final String title;

  int get totalDurationMs => cues.isEmpty
      ? 0
      : cues.map((c) => c.endMs).reduce((a, b) => a > b ? a : b);

  SubtitleDocument copyWith({
    List<SubtitleCue>? cues,
    String? language,
    String? title,
  }) => SubtitleDocument(
    cues: cues ?? this.cues,
    sourcePath: sourcePath,
    language: language ?? this.language,
    title: title ?? this.title,
  );
}
