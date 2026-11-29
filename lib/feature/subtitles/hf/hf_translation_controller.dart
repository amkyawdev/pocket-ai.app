import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/media/subtitle-engine/srt_parser.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';
import 'package:pocket_studio/media/subtitle-engine/hf_translation_service.dart';
import 'package:pocket_studio/media/subtitle-engine/translation_chunker.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

enum HfTranslationPhase { idle, checking, ready, translating, done, error, cancelled }

class HfTranslationState {
  const HfTranslationState({
    this.phase = HfTranslationPhase.idle,
    this.backendStatus,
    this.backendChecked = false,
    this.modelId,
    this.sourceLang = 'en',
    this.targetLang = 'my',
    this.completed = 0,
    this.total = 0,
    this.translatedDoc,
    this.translatedText,
    this.outputPath,
    this.error,
    this.licenseWarning,
  });

  final HfTranslationPhase phase;
  final HfBackendStatus? backendStatus;
  final bool backendChecked;
  final String? modelId;
  final String sourceLang;
  final String targetLang;
  final int completed;
  final int total;
  final SubtitleDocument? translatedDoc;
  final String? translatedText;
  final String? outputPath;
  final String? error;
  final String? licenseWarning;

  bool get translating => phase == HfTranslationPhase.translating;
  double get progress => total == 0 ? 0 : completed / total;

  HfTranslationState copyWith({
    HfTranslationPhase? phase,
    HfBackendStatus? backendStatus,
    bool clearBackend = false,
    bool? backendChecked,
    String? modelId,
    String? sourceLang,
    String? targetLang,
    int? completed,
    int? total,
    SubtitleDocument? translatedDoc,
    bool clearTranslated = false,
    String? translatedText,
    String? outputPath,
    bool clearOutput = false,
    String? error,
    bool clearError = false,
    String? licenseWarning,
    bool clearWarning = false,
  }) => HfTranslationState(
    phase: phase ?? this.phase,
    backendStatus: clearBackend ? null : (backendStatus ?? this.backendStatus),
    backendChecked: backendChecked ?? this.backendChecked,
    modelId: modelId ?? this.modelId,
    sourceLang: sourceLang ?? this.sourceLang,
    targetLang: targetLang ?? this.targetLang,
    completed: completed ?? this.completed,
    total: total ?? this.total,
    translatedDoc: clearTranslated ? null : (translatedDoc ?? this.translatedDoc),
    translatedText: clearTranslated ? null : (translatedText ?? this.translatedText),
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
    licenseWarning: clearWarning ? null : (licenseWarning ?? this.licenseWarning),
  );
}

/// Translates SRT through the backend HF proxy with chunk progress,
/// cancellation and SRT-preserving output (cue ids/timestamps untouched).
class HfTranslationController extends StateNotifier<HfTranslationState> {
  HfTranslationController({
    required HfTranslationService service,
    required FileLocations locations,
  }) : _service = service,
       _locations = locations,
       super(const HfTranslationState());

  final HfTranslationService _service;
  final FileLocations _locations;
  bool _cancelled = false;

  Future<void> init() async {
    if (state.backendChecked) return;
    if (!_service.client.isConfigured) {
      state = state.copyWith(
        phase: HfTranslationPhase.error,
        backendChecked: true,
        error: 'No Hugging Face backend URL configured. Build with '
            '--dart-define=HF_BACKEND_URL=https://<worker>',
      );
      return;
    }
    state = state.copyWith(phase: HfTranslationPhase.checking);
    try {
      final status = await _service.client.status();
      _applyClientStatus(status);
    } on HfException catch (e) {
      state = state.copyWith(
        phase: HfTranslationPhase.error,
        backendChecked: true,
        error: 'Provider check failed: ${e.message}',
      );
    } catch (e) {
      state = state.copyWith(
        phase: HfTranslationPhase.error,
        backendChecked: true,
        error: 'Provider check failed: $e',
      );
    }
  }

  void _applyClientStatus(HfBackendStatus status) {
    final candidates = HfModelRegistry.restrictedTo(
      HfTask.translation,
      status.allowedModels,
    );
    final selected = candidates.isNotEmpty
        ? candidates.first
        : HfModelRegistry.nllb200Distilled600M;
    state = state.copyWith(
      phase: HfTranslationPhase.ready,
      backendStatus: status,
      backendChecked: true,
      modelId: selected.id,
      licenseWarning: _warningFor(selected),
    );
  }

  void setModel(String modelId) {
    final effective =
        HfModelRegistry.byId(modelId) ??
        HfModelRegistry.byId(state.modelId ?? '');
    state = state.copyWith(
      modelId: effective?.id ?? modelId,
      licenseWarning: effective == null ? null : _warningFor(effective),
    );
  }

  void setLanguages({required String source, required String target}) {
    state = state.copyWith(sourceLang: source, targetLang: target);
  }

  void cancel() {
    _cancelled = true;
  }

  Future<bool> translateSrt(SubtitleDocument document) async {
    final model = HfModelRegistry.byId(state.modelId ?? '');
    final source = HfLanguageCodes.resolve(state.sourceLang);
    final target = HfLanguageCodes.resolve(state.targetLang);
    if (model == null || source == null || target == null) {
      return _fail('Select a model and valid languages first.');
    }
    if (state.translating) return false;
    _cancelled = false;
    state = state.copyWith(
      phase: HfTranslationPhase.translating,
      completed: 0,
      total: 0,
      clearOutput: true,
      clearError: true,
    );
    try {
      final total = HfTranslationChunker.fromSrt(document).length;
      final translated = await _service.translateSrt(
        model: model,
        document: document,
        source: source,
        target: target,
        onProgress: (done, totalDone) {
          state = state.copyWith(completed: done, total: totalDone);
        },
        isCancelled: () => _cancelled,
      );
      if (_cancelled || !mounted) {
        state = state.copyWith(
          phase: HfTranslationPhase.cancelled,
          clearTranslated: true,
        );
        return false;
      }
      final path = await _saveSrt(translated, model);
      state = state.copyWith(
        phase: HfTranslationPhase.done,
        translatedDoc: translated,
        outputPath: path,
        completed: total,
        total: total,
      );
      return true;
    } on HfException catch (e) {
      return _fail(e.message);
    } catch (e) {
      return _fail('Translation failed: $e');
    }
  }

  Future<bool> translateTxt(List<String> paragraphs) async {
    final model = HfModelRegistry.byId(state.modelId ?? '');
    final source = HfLanguageCodes.resolve(state.sourceLang);
    final target = HfLanguageCodes.resolve(state.targetLang);
    if (model == null || source == null || target == null) {
      return _fail('Select a model and valid languages first.');
    }
    if (state.translating) return false;
    _cancelled = false;
    state = state.copyWith(
      phase: HfTranslationPhase.translating,
      completed: 0,
      total: 0,
      clearTranslated: true,
      clearOutput: true,
      clearError: true,
    );
    try {
      final chunks = HfTranslationChunker.fromText(
        paragraphs,
        maxChars: model.maxInputChars,
      );
      final total = chunks.length;
      final texts = await _service.translateText(
        model: model,
        paragraphs: paragraphs,
        source: source,
        target: target,
        onProgress: (done, totalDone) {
          state = state.copyWith(completed: done, total: totalDone);
        },
        isCancelled: () => _cancelled,
      );
      if (_cancelled || !mounted) {
        state = state.copyWith(
          phase: HfTranslationPhase.cancelled,
          clearTranslated: true,
        );
        return false;
      }
      final joined = texts.join('\n');
      final path = await _saveTxt(joined, model);
      state = state.copyWith(
        phase: HfTranslationPhase.done,
        translatedText: joined,
        outputPath: path,
        completed: total,
        total: total,
      );
      return true;
    } on HfException catch (e) {
      return _fail(e.message);
    } catch (e) {
      return _fail('Translation failed: $e');
    }
  }

  Future<String> _saveTxt(String content, HfModelSpec model) async {
    final dir = await _locations.renderOutput();
    final safe = _safeName(model.id);
    final path =
        '${dir.path}/hf_txt_${safe}_${DateTime.now().millisecondsSinceEpoch}.txt';
    await File(path).writeAsString(content, flush: true);
    return path;
  }

  Future<String> _saveSrt(SubtitleDocument doc, HfModelSpec model) async {
    final dir = await _locations.renderOutput();
    final safe = _safeName(model.id);
    final path = '${dir.path}/hf_${safe}_${DateTime.now().millisecondsSinceEpoch}.srt';
    await File(path).writeAsString(SrtParser.serialize(doc, useTranslation: true), flush: true);
    return path;
  }

  bool _fail(String message) {
    state = state.copyWith(phase: HfTranslationPhase.error, error: message);
    return false;
  }

  static String _safeName(String id) =>
      id.split('/').last.replaceAll(RegExp(r'[^\w]+'), '_');

  static String? _warningFor(HfModelSpec m) {
    if (m.licenseUnknown) {
      return '${m.id} has an unknown licence. Treat it as all-rights-reserved '
          'until the rightsholder clarifies; it is not cleared for any use.';
    }
    if (m.isNonCommercial) {
      return '${m.id} is licensed non-commercial (CC-BY-NC-4.0). Do not use it '
          'for commercial/paid products. Availability is not guaranteed.';
    }
    return null;
  }
}
