import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';
import 'package:pocket_studio/core/network/hf/hf_client.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';
import 'package:pocket_studio/media/subtitle-engine/translation_chunker.dart';

/// Translation adapter: maps translatable units onto a model's inference
/// parameters (here NLLB's FLORES-200 `src_lang`/`tgt_lang`), translates
/// chunk-by-chunk in source order, and reports chunk progress. SRT cue ids and
/// timestamps flow through untouched.
class HfTranslationService {
  HfTranslationService({required this.client, HfRetryPolicy? retry})
    : _retry = retry ?? const HfRetryPolicy();

  final HfInferenceTransport client;
  final HfRetryPolicy _retry;

  /// Translates [units] in order. Returns one string per input unit (1:1).
  Future<List<String>> translateUnits({
    required HfModelSpec model,
    required List<TranslatableUnit> units,
    required HfLanguage source,
    required HfLanguage target,
    void Function(int completed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (model.task != HfTask.translation) {
      throw const HfException(
        HfErrorKind.invalidConfig,
        'Selected model is not a translation model.',
      );
    }
    if (!HfLanguageCodes.modelSupportsPair(model, source, target)) {
      throw HfException(
        HfErrorKind.invalidConfig,
        '${model.id} does not support ${source.name} -> ${target.name}.',
      );
    }
    final results = <String>[];
    for (var i = 0; i < units.length; i++) {
      if (isCancelled?.call() ?? false) {
        throw const HfException(HfErrorKind.cancelled, 'Cancelled by user.');
      }
      final translated = await _retry.run(
        () => client.infer(
          model: model.id,
          inputs: units[i].text,
          parameters: {
            'src_lang': HfLanguageCodes.floresOrIso(source),
            'tgt_lang': HfLanguageCodes.floresOrIso(target),
          },
        ).then((res) => _extractText(res, model.id)),
        isCancelled: isCancelled,
      );
      results.add(translated);
      onProgress?.call(i + 1, units.length);
    }
    return results;
  }

  /// Translates an SRT document, returning a new document where each cue keeps
  /// its exact index and timestamps and the translation is stored in
  /// `cue.translation`. Untranslated (empty) cues are skipped.
  Future<SubtitleDocument> translateSrt({
    required HfModelSpec model,
    required SubtitleDocument document,
    required HfLanguage source,
    required HfLanguage target,
    void Function(int completed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final units = HfTranslationChunker.fromSrt(document);
    final texts = await translateUnits(
      model: model,
      units: units,
      source: source,
      target: target,
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
    final byIndex = <int, String>{};
    for (var i = 0; i < units.length; i++) {
      final unit = units[i];
      byIndex[unit.index] = texts[i];
    }
    return SubtitleDocument(
      cues: [
        for (final cue in document.cues)
          cue.copyWith(translation: byIndex[cue.index]),
      ],
      language: target.iso6391,
      title: document.title,
      sourcePath: document.sourcePath,
    );
  }

  /// Translates plain-text paragraphs. Order is preserved; a paragraph that had
  /// to be split returns one result per fragment, in order.
  Future<List<String>> translateText({
    required HfModelSpec model,
    required List<String> paragraphs,
    required HfLanguage source,
    required HfLanguage target,
    void Function(int completed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final units = HfTranslationChunker.fromText(
      paragraphs,
      maxChars: model.maxInputChars,
    );
    return translateUnits(
      model: model,
      units: units,
      source: source,
      target: target,
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  String _extractText(HfInferenceResponse res, String modelId) {
    // The backend forwards the upstream payload under `outputs`; shape varies
    // by HF API generation: list of {translation_text} / {generated_text},
    // plain string, or {outputs: [...]}.
    final outputs = res.json?['outputs'];
    if (outputs is String) {
      final t = outputs.trim();
      if (t.isNotEmpty) return t;
    }
    if (outputs is List) {
      final parts = <String>[];
      for (final item in outputs) {
        if (item is String) {
          if (item.trim().isNotEmpty) parts.add(item.trim());
        } else if (item is Map) {
          final s = item['translation_text'] ?? item['generated_text'];
          if (s is String && s.trim().isNotEmpty) parts.add(s.trim());
        }
      }
      if (parts.isNotEmpty) return parts.join('\n');
    }
    if (outputs is Map) {
      final s = outputs['translation_text'] ??
          outputs['generated_text'] ??
          outputs['text'];
      if (s is String && s.trim().isNotEmpty) return s.trim();
    }
    throw HfException(
      HfErrorKind.upstreamRejected,
      'Model $modelId returned an unparseable translation.',
    );
  }
}