import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

/// Parses, edits and serializes SubRip (.srt) subtitle documents.
///
/// Pure Dart, fully unit-tested. Operations are non-destructive: parsing normalizes
/// cue indices; editing produces renumbered cues.
class SrtParser {
  SrtParser._();

  static final RegExp _timingLine = RegExp(
    r'^\s*(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})\s*$',
  );

  /// Parses SRT content into a [SubtitleDocument]. Cues are renumbered 1..n in
  /// start-time order, ignoring the input cue numbers.
  static SubtitleDocument parse(String content, {String? sourcePath}) {
    final blocks = content
        .replaceAll('\r\n', '\n')
        .split(RegExp(r'\n\s*\n'))
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();

    final cues = <SubtitleCue>[];
    for (final block in blocks) {
      final lines = block.split('\n').where((l) => l.isNotEmpty).toList();
      if (lines.isEmpty) continue;

      final timingIndex = lines.indexWhere((l) => _timingLine.hasMatch(l));
      if (timingIndex < 0) {
        throw FormatException('Missing timing line in block:\n$block');
      }

      final match = _timingLine.firstMatch(lines[timingIndex])!;
      final startMs = _toMs(match, 1);
      final endMs = _toMs(match, 5);
      final text = lines.sublist(timingIndex + 1).join('\n').trim();

      cues.add(
        SubtitleCue(
          index: cues.length + 1,
          startMs: startMs,
          endMs: endMs,
          text: text,
        ),
      );
    }

    cues.sort((a, b) => a.startMs.compareTo(b.startMs));
    for (var i = 0; i < cues.length; i++) {
      cues[i] = cues[i].copyWith(index: i + 1);
    }

    return SubtitleDocument(cues: cues, sourcePath: sourcePath);
  }

  static int _toMs(RegExpMatch m, int group) {
    final h = int.parse(m.group(group)!);
    final min = int.parse(m.group(group + 1)!);
    final sec = int.parse(m.group(group + 2)!);
    final milli = int.parse(m.group(group + 3)!.padRight(3, '0'));
    return ((h * 60 + min) * 60 + sec) * 1000 + milli;
  }

  static String _clock(int ms) {
    final total = (ms < 0 ? 0 : ms) ~/ 1;
    final h = total ~/ 3_600_000;
    final m = (total % 3_600_000) ~/ 60_000;
    final s = (total % 60_000) ~/ 1000;
    final milli = total % 1000;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')},${milli.toString().padLeft(3, '0')}';
  }

  /// Serializes cues to standard SRT text with sequential numbering.
  static String serialize(SubtitleDocument doc, {bool useTranslation = false}) {
    final buffer = StringBuffer();
    var index = 0;
    for (final cue in doc.cues) {
      index++;
      final text = useTranslation && cue.translation != null
          ? cue.translation!
          : cue.text;
      buffer.writeln(index);
      buffer.writeln('${_clock(cue.startMs)} --> ${_clock(cue.endMs)}');
      buffer.writeln(text);
      if (index < doc.cues.length) buffer.writeln();
    }
    return buffer.toString();
  }

  // ---- Editing helpers (return new documents) -----------------------------

  static SubtitleDocument addCue(SubtitleDocument doc, SubtitleCue cue) {
    final cues = [...doc.cues, cue];
    cues.sort((a, b) => a.startMs.compareTo(b.startMs));
    return doc.copyWith(
      cues: [
        for (var i = 0; i < cues.length; i++) cues[i].copyWith(index: i + 1),
      ],
    );
  }

  static SubtitleDocument updateCue(
    SubtitleDocument doc,
    int index,
    SubtitleCue cue,
  ) {
    final cues = [...doc.cues];
    if (index < 0 || index >= cues.length) return doc;
    cues[index] = cue.copyWith(index: index + 1);
    return doc.copyWith(
      cues: [
        for (var i = 0; i < cues.length; i++) cues[i].copyWith(index: i + 1),
      ],
    );
  }

  static SubtitleDocument removeCue(SubtitleDocument doc, int index) {
    final cues = [...doc.cues]..removeAt(index);
    return doc.copyWith(
      cues: [
        for (var i = 0; i < cues.length; i++) cues[i].copyWith(index: i + 1),
      ],
    );
  }

  /// Moves a cue's start/end by [deltaMs], clamped to non-negative positions.
  static SubtitleDocument shiftCue(
    SubtitleDocument doc,
    int index,
    int deltaMs,
  ) {
    final cues = [...doc.cues];
    if (index < 0 || index >= cues.length) return doc;
    final cue = cues[index];
    cues[index] = cue.copyWith(
      startMs: (cue.startMs + deltaMs).clamp(0, 1 << 40),
      endMs: (cue.endMs + deltaMs).clamp(0, 1 << 40),
    );
    return doc.copyWith(cues: cues);
  }

  /// Shifts every cue by [deltaMs] (positive = later). Used for sync.
  static SubtitleDocument shiftAll(SubtitleDocument doc, int deltaMs) {
    final cues = [
      for (final c in doc.cues)
        c.copyWith(
          startMs: (c.startMs + deltaMs).clamp(0, 1 << 40),
          endMs: (c.endMs + deltaMs).clamp(0, 1 << 40),
        ),
    ];
    return doc.copyWith(cues: cues);
  }
}
