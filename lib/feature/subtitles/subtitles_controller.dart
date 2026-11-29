import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/feature/subtitles/subtitle_repository.dart';
import 'package:pocket_studio/media/subtitle-engine/srt_parser.dart';
import 'package:pocket_studio/media/subtitle-engine/translation_service.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

enum SubtitlesAction { none, exporting, saving }

class SubtitlesState {
  const SubtitlesState({
    this.doc,
    this.loading = false,
    this.translating = false,
    this.action = SubtitlesAction.none,
    this.error,
    this.info,
    this.savedPath,
  });

  final SubtitleDocument? doc;
  final bool loading;
  final bool translating;
  final SubtitlesAction action;
  final String? error;
  final String? info;
  final String? savedPath;

  SubtitlesState copyWith({
    SubtitleDocument? doc,
    bool? loading,
    bool? translating,
    SubtitlesAction? action,
    String? error,
    bool clearError = false,
    String? info,
    bool clearInfo = false,
    String? savedPath,
  }) => SubtitlesState(
    doc: doc ?? this.doc,
    loading: loading ?? this.loading,
    translating: translating ?? this.translating,
    action: action ?? this.action,
    error: clearError ? null : (error ?? this.error),
    info: clearInfo ? null : (info ?? this.info),
    savedPath: savedPath ?? this.savedPath,
  );
}

class SubtitlesController extends StateNotifier<SubtitlesState> {
  SubtitlesController({
    required SubtitleRepository repository,
    required SubtitleTranslationService translation,
  }) : _repo = repository,
       _translation = translation,
       super(const SubtitlesState());

  final SubtitleRepository _repo;
  final SubtitleTranslationService _translation;

  /// Seeds the editor with an already-applied document (e.g. reopening the
  /// subtitle dialog after applying cues to the timeline).
  void loadDocument(SubtitleDocument doc) {
    state = SubtitlesState(doc: doc);
  }

  Future<bool> importFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt', 'txt'],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return false;
    final path = result.files.single.path;
    if (path == null) return false;
    try {
      final doc = await _repo.importFromFile(path);
      state = SubtitlesState(
        doc: doc,
        info: 'Imported ${doc.cues.length} cues from ${_name(path)}.',
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(error: 'Could not import subtitle file.');
      return false;
    }
  }

  String _name(String path) => path.split(RegExp(r'[/\\]')).last;

  bool updateCue(int index, int startMs, int endMs, String text) {
    final doc = state.doc;
    if (doc == null) return false;
    if (endMs < startMs) {
      state = state.copyWith(
        error: 'Cue end time must be after its start time.',
      );
      return false;
    }
    final next = SrtParser.updateCue(
      doc,
      index,
      SubtitleCue(
        index: index + 1,
        startMs: startMs,
        endMs: endMs,
        text: text,
        translation: doc.cues[index].translation,
      ),
    );
    state = state.copyWith(doc: next, clearError: true);
    return true;
  }

  void addCue() {
    final doc = state.doc;
    if (doc == null) return;
    final at = doc.totalDurationMs + 500;
    state = state.copyWith(
      doc: SrtParser.addCue(
        doc,
        SubtitleCue(
          index: doc.cues.length + 1,
          startMs: at,
          endMs: at + 2000,
          text: '',
        ),
      ),
    );
  }

  void deleteCue(int index) {
    final doc = state.doc;
    if (doc == null || index >= doc.cues.length) return;
    state = state.copyWith(doc: SrtParser.removeCue(doc, index));
  }

  void shiftAll(int deltaMs) {
    final doc = state.doc;
    if (doc == null || deltaMs == 0) return;
    state = state.copyWith(
      doc: SrtParser.shiftAll(doc, deltaMs),
      info: 'Synced all cues by ${deltaMs >= 0 ? '+' : ''}${deltaMs}ms.',
    );
  }

  Future<bool> translate(String toLanguage) async {
    final doc = state.doc;
    if (doc == null || doc.cues.isEmpty) return false;
    state = state.copyWith(
      translating: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      final translated = await _translation.translate(
        doc,
        toLanguage: toLanguage,
      );
      state = state.copyWith(doc: translated, translating: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(error: e.message, translating: false);
      return false;
    } catch (e) {
      state = state.copyWith(
        error:
            'Translation failed. ${e.toString().replaceFirst('Exception: ', '')}',
        translating: false,
      );
      return false;
    }
  }

  Future<bool> export({bool useTranslation = false}) async {
    final doc = state.doc;
    if (doc == null) return false;
    state = state.copyWith(action: SubtitlesAction.exporting, clearError: true);
    try {
      final base = useTranslation ? '${doc.title}_translated' : doc.title;
      final saved = await _repo.saveSrt(doc, fileName: base);
      if (useTranslation) {
        // Overwrite with translated SRT content so the exported file matches
        // the user's choice.
        await saved.writeAsString(
          SrtParser.serialize(doc, useTranslation: true),
          flush: true,
        );
      }
      state = state.copyWith(
        action: SubtitlesAction.none,
        savedPath: saved.path,
        info:
            'Saved ${useTranslation ? 'translated ' : ''}SRT to ${saved.path}.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        action: SubtitlesAction.none,
        error: 'Could not export SRT file.',
      );
      return false;
    }
  }

  String previewSrt({bool useTranslation = false}) {
    final doc = state.doc;
    return doc == null
        ? ''
        : SrtParser.serialize(doc, useTranslation: useTranslation);
  }
}
