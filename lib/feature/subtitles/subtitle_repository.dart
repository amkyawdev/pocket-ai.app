import 'dart:io';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';
import 'package:pocket_studio/media/subtitle-engine/srt_parser.dart';

/// Imports, persists and exports subtitle files. SRT/TXT imports land in the
/// `documents/` area; parsed/edited files are written to `subtitles/`.
class SubtitleRepository {
  SubtitleRepository(this.locations);

  final FileLocations locations;

  /// Imports an SRT or plain-text subtitle file.
  Future<SubtitleDocument> importFromFile(String path, {String? title}) async {
    final file = File(path);
    if (!await file.exists()) {
      throw ValidationException('File not found: $path');
    }
    final content = await file.readAsString();
    final lower = path.toLowerCase();
    if (lower.endsWith('.srt')) {
      return SrtParser.parse(
        content,
        sourcePath: path,
      ).copyWith(title: title ?? _name(path));
    }
    if (lower.endsWith('.txt')) {
      final lines = content
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      return SubtitleDocument(
        cues: [
          for (var i = 0; i < lines.length; i++)
            SubtitleCue(
              index: i + 1,
              startMs: i * 3000,
              endMs: i * 3000 + 3000,
              text: lines[i],
            ),
        ],
        title: title ?? _name(path),
      );
    }
    throw ValidationException(
      'Unsupported subtitle file. Import .srt or .txt files.',
    );
  }

  /// Saves edited subtitles as SRT into the `subtitles/` storage area.
  Future<File> saveSrt(SubtitleDocument doc, {String? fileName}) async {
    final dir = await locations.subtitles();
    final safeName = (fileName ?? doc.title)
        .replaceAll(RegExp(r'[^\w\- ]'), '_')
        .trim();
    final path = '${dir.path}/${safeName}.srt';
    final file = File(path);
    await file.writeAsString(SrtParser.serialize(doc), flush: true);
    return file;
  }

  /// Exports SRT text (optionally using machine translations).
  String exportSrt(SubtitleDocument doc, {bool useTranslation = false}) =>
      SrtParser.serialize(doc, useTranslation: useTranslation);

  static String _name(String path) =>
      path.split(RegExp(r'[/\\]')).last.split('.').first;
}
