/// Language-code helpers for Hugging Face models.
///
/// NLLB-style models use FLORES-200 codes (`eng_Latn`, `mya_Mymr`); TTS models
/// may want `mya` or a name. These helpers centralise the mapping and
/// validation so the UI never has to reason about raw codes.
library;

import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';

abstract final class HfLanguageCodes {
  static const english = HfLanguage(
    iso6391: 'en',
    iso6393: 'eng',
    flores: 'eng_Latn',
    name: 'English',
  );
  static const burmese = HfLanguage(
    iso6391: 'my',
    iso6393: 'mya',
    flores: 'mya_Mymr',
    name: 'Burmese (မြန်မာ)',
  );

  static const known = <HfLanguage>[english, burmese];

  static final Map<String, HfLanguage> byIso6391 = {
    for (final l in known) l.iso6391: l,
  };
  static final Map<String, HfLanguage> byIso6393 = {
    for (final l in known) l.iso6393: l,
  };
  static final Map<String, HfLanguage> byFlores = {
    for (final l in known) l.flores: l,
  };

  /// Resolves a user-facing code (`en`, `my`, `eng`, `mya`, `mya_Mymr`, …).
  /// Returns null for an unknown/unsupported language.
  static HfLanguage? resolve(String input) {
    final code = input.trim().toLowerCase();
    return byIso6391[code] ?? byIso6393[code] ?? byFlores[input.trim()];
  }

  /// True if [model] can translate from [source] to [target].
  static bool modelSupportsPair(
    HfModelSpec model,
    HfLanguage source,
    HfLanguage target,
  ) {
    final srcOk = model.supportedSourceLanguages.isEmpty ||
        model.supportedSourceLanguages.any(
          (l) => l.iso6393 == source.iso6393,
        );
    final tgtOk = model.supportedTargetLanguages.any(
      (l) => l.iso6393 == target.iso6393,
    );
    return srcOk && tgtOk;
  }

  /// The FLORES-200 code for [lang], falling back to iso6393 if absent.
  static String floresOrIso(HfLanguage lang) {
    if (byFlores[lang.flores] != null) return lang.flores;
    if (lang.flores.isNotEmpty) return lang.flores;
    return lang.iso6393;
  }
}