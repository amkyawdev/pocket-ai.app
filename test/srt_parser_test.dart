import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_studio/media/subtitle-engine/srt_parser.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

const _sample = '''
1
00:00:01,000 --> 00:00:04,000
Hello world

2
00:00:05,100 --> 00:00:06,500
Second cue
line two

3
00:00:07,000 --> 00:00:09,250
Last cue
''';

void main() {
  group('SrtParser.parse', () {
    test('parses cues, timings and multiline text', () {
      final doc = SrtParser.parse(_sample);
      expect(doc.cues.length, 3);
      expect(doc.cues[0].startMs, 1000);
      expect(doc.cues[0].endMs, 4000);
      expect(doc.cues[0].text, 'Hello world');
      expect(doc.cues[1].index, 2);
      expect(doc.cues[1].text, 'Second cue\nline two');
      expect(doc.cues[2].endMs, 9250);
    });

    test('renumbers out-of-order cues by start time', () {
      const messy = '''
5
00:00:10,000 --> 00:00:12,000
later

1
00:00:00,000 --> 00:00:01,000
earlier
''';
      final doc = SrtParser.parse(messy);
      expect(doc.cues.length, 2);
      expect(doc.cues[0].text, 'earlier');
      expect(doc.cues[0].index, 1);
      expect(doc.cues[1].text, 'later');
      expect(doc.cues[1].index, 2);
    });

    test('handles CRLF and dot millisecond separators', () {
      const crlf = '1\r\n00:00:01.500 --> 00:00:03.000\r\nTxt\r\n';
      final doc = SrtParser.parse(crlf);
      expect(doc.cues.single.startMs, 1500);
    });

    test('throws on blocks without a timing line', () {
      expect(() => SrtParser.parse('1\njust text'), throwsFormatException);
    });
  });

  group('SrtParser.serialize', () {
    test('round-trips a parsed document', () {
      final doc = SrtParser.parse(_sample);
      final out = SrtParser.serialize(doc);
      final reparsed = SrtParser.parse(out);
      expect(reparsed.cues.length, doc.cues.length);
      expect(reparsed.cues[1].text, doc.cues[1].text);
      expect(reparsed.cues[2].endMs, doc.cues[2].endMs);
    });
  });

  group('editing helpers', () {
    final doc = SrtParser.parse(_sample);

    test('add cue keeps ascending order and renumbers', () {
      final updated = SrtParser.addCue(
        doc,
        const SubtitleCue(
          index: 4,
          startMs: 4500,
          endMs: 5000,
          text: 'inserted',
        ),
      );
      expect(updated.cues.length, 4);
      final indexes = updated.cues.map((c) => c.index).toList();
      expect(indexes, [1, 2, 3, 4]);
      expect(updated.cues[1].text, 'inserted');
    });

    test('update and remove cue', () {
      final updated = SrtParser.updateCue(
        doc,
        1,
        const SubtitleCue(index: 1, startMs: 1000, endMs: 3000, text: 'edited'),
      );
      expect(updated.cues[1].text, 'edited');
      expect(updated.cues[1].endMs, 3000);

      final removed = SrtParser.removeCue(updated, 1);
      expect(removed.cues.length, 2);
      expect(removed.cues.first.text, 'Hello world');
      expect(removed.cues.last.text, 'Last cue');
    });

    test('shift all syncs every cue', () {
      final shifted = SrtParser.shiftAll(doc, 1000);
      expect(shifted.cues[0].startMs, 2000);
      expect(shifted.cues[2].endMs, 10250);
    });

    test('shift never goes negative', () {
      final shifted = SrtParser.shiftAll(doc, -5000);
      expect(shifted.cues.first.startMs, 0);
    });
  });
}
