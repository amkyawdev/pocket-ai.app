import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

/// One translatable unit. SRT cues and plain paragraphs are both turned into
/// units so the translation service can process them uniformly while still
/// preserving SRT cue ids and timestamps exactly.
sealed class TranslatableUnit {
  const TranslatableUnit();
  String get text;
}

/// A single SRT cue. `index`/`startMs`/`endMs` are the source-of-truth
/// identity and must never change during translation.
final class CueUnit extends TranslatableUnit {
  const CueUnit({
    required this.index,
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final int index;
  final int startMs;
  final int endMs;

  @override
  final String text;
}

/// A plain-text paragraph (or sentence fragment) in source order.
final class TextUnit extends TranslatableUnit {
  const TextUnit({required this.order, required this.text});

  final int order;

  @override
  final String text;
}

/// Splits source material into translation units, preserving order and — for
/// SRT — exact cue ids/timestamps. Units are what the translation service
/// sends (possibly batched) to the model, and what drives chunk progress.
abstract final class HfTranslationChunker {
  /// One unit per non-empty cue, verbatim order.
  static List<CueUnit> fromSrt(SubtitleDocument doc) => [
    for (final cue in doc.cues)
      if (cue.text.trim().isNotEmpty)
        CueUnit(
          index: cue.index,
          startMs: cue.startMs,
          endMs: cue.endMs,
          text: cue.text,
        ),
  ];

  /// One unit per paragraph; over-long paragraphs are split at sentence
  /// boundaries so no unit exceeds [maxChars].
  static List<TextUnit> fromText(
    List<String> paragraphs, {
    int maxChars = 4000,
  }) {
    final units = <TextUnit>[];
    var order = 0;
    for (final raw in paragraphs) {
      final paragraph = raw.trim();
      if (paragraph.isEmpty) continue;
      for (final piece in _splitAtSentences(paragraph, maxChars)) {
        final trimmed = piece.trim();
        if (trimmed.isEmpty) continue;
        units.add(TextUnit(order: order++, text: trimmed));
      }
    }
    return units;
  }

  /// Splits [text] into pieces of at most [maxChars] characters, preferring
  /// sentence boundaries; falls back to a word boundary and then a hard cut.
  static List<String> _splitAtSentences(String text, int maxChars) {
    if (text.length <= maxChars) return [text];
    final pieces = <String>[];
    var rest = text;
    while (rest.length > maxChars) {
      final window = rest.substring(0, maxChars);
      final cut = _lastBoundary(window, maxChars);
      final piece = rest.substring(0, cut);
      pieces.add(piece);
      rest = rest.substring(cut).trimLeft();
      if (rest.isEmpty) break;
    }
    pieces.add(rest);
    return pieces.where((p) => p.trim().isNotEmpty).toList();
  }

  static int _lastBoundary(String window, int maxChars) {
    // Prefer the last sentence-ending punctuation in the later half of the
    // window so pieces stay near maxChars while ending on a sentence.
    for (var i = window.length - 1; i >= maxChars ~/ 2; i--) {
      if (_isSentenceEnd(window[i])) {
        if (i + 1 < window.length && window[i + 1] == ' ') return i + 2;
        return i + 1;
      }
    }
    final space = window.lastIndexOf(' ');
    return space >= maxChars ~/ 2 ? space + 1 : maxChars;
  }

  static bool _isSentenceEnd(String c) =>
      c == '.' || c == '!' || c == '?' || c == '…' || c == '။';
}