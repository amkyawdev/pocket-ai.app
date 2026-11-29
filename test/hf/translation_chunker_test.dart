import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/subtitle-engine/translation_chunker.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

void main() {
  group('fromSrt', () {
    test('produces one unit per non-empty cue preserving order/timestamps', () {
      final doc = SubtitleDocument(cues: const [
        SubtitleCue(index: 1, startMs: 0, endMs: 1000, text: 'Hello'),
        SubtitleCue(index: 2, startMs: 1000, endMs: 2000, text: '   '),
        SubtitleCue(index: 3, startMs: 2000, endMs: 3000, text: 'World'),
      ]);
      final units = HfTranslationChunker.fromSrt(doc);
      expect(units, hasLength(2));
      final first = units[0];
      expect(first, isA<CueUnit>());
      expect(first.index, 1);
      expect(first.startMs, 0);
      expect(first.endMs, 1000);
      expect(units[1].text, 'World');
    });
  });

  group('fromText', () {
    test('keeps short paragraphs intact and in order', () {
      final units = HfTranslationChunker.fromText(['First.', 'Second.']);
      expect(units.map((u) => u.text).toList(), ['First.', 'Second.']);
      expect(units.map((u) => u.order).toList(), [0, 1]);
    });

    test('splits an over-long paragraph at sentence boundaries', () {
      final long = List.filled(200, 'Sentence one two three.').join(' ');
      final units = HfTranslationChunker.fromText([long], maxChars: 200);
      expect(units.length, greaterThan(1));
      // No unit exceeds the cap.
      for (final u in units) {
        expect(u.text.length, lessThanOrEqualTo(210));
      }
      // Source order is preserved (concatenation matches the original text).
      expect(units.map((u) => u.text).join(' '), long);
    });

    test('splits even when there is no whitespace', () {
      final noSpaces = 'a' * 500;
      final units = HfTranslationChunker.fromText([noSpaces], maxChars: 100);
      expect(units, hasLength(5));
    });

    test('drops empty paragraphs', () {
      final units = HfTranslationChunker.fromText(['', '   ', 'Keep']);
      expect(units, hasLength(1));
      expect(units.first.text, 'Keep');
    });
  });
}