/// Model catalog metadata for the Hugging Face provider subsystem.
///
/// The Dart side never holds a Hugging Face token. These records describe
/// *candidates*; whether a model actually works on an inference route depends
/// on the server-side token, the HF account/plan and per-model quotas, which
/// must be verified at runtime (see `docs/huggingface_providers.md`).
library;

enum HfTask { translation, textToSpeech }

/// License class derived from the Hugging Face model card.
enum HfLicense {
  /// Available for commercial use (still verify exact terms on the card).
  commercial,

  /// Non-commercial licence (e.g. CC-BY-NC-4.0) — NOT cleared for commercial use.
  nonCommercial,

  /// No licence tag on the model card; treat as "all rights reserved" until
  /// the rightsholder states otherwise. Do not ship these by default.
  unknown,
}

/// A language as the models understand it. `iso6391`/`iso6393` are standard
/// codes; `flores` is the Facebook FLORES-200 code used by NLLB-style models.
class HfLanguage {
  const HfLanguage({
    required this.iso6391,
    required this.iso6393,
    required this.flores,
    required this.name,
  });

  final String iso6391;
  final String iso6393;
  final String flores;
  final String name;

  bool get isBurmese => iso6391 == 'my' || iso6393 == 'mya';
  bool get isEnglish => iso6391 == 'en' || iso6393 == 'eng';

  Map<String, dynamic> toJson() => {
    'iso6391': iso6391,
    'iso6393': iso6393,
    'flores': flores,
    'name': name,
  };
}

/// A model a Pocket Studio feature can offer through the backend proxy.
class HfModelSpec {
  const HfModelSpec({
    required this.id,
    required this.task,
    required this.license,
    required this.supportedTargetLanguages,
    this.licenseUrl,
    this.note,
    this.supportedSourceLanguages = const [],
    this.maxInputChars = 4000,
    this.timeout = const Duration(seconds: 120),
    this.supportsSpeed = false,
    this.supportsVoice = false,
    this.enabledByDefault = false,
    this.commerciallyCleared = false,
  });

  final String id;
  final HfTask task;
  final HfLicense license;

  /// Model card URL (license source). Null when the card has no licence tag.
  final String? licenseUrl;
  final String? note;

  final List<HfLanguage> supportedSourceLanguages;
  final List<HfLanguage> supportedTargetLanguages;
  final int maxInputChars;
  final Duration timeout;
  final bool supportsSpeed;
  final bool supportsVoice;

  /// Whether the app should preselect this model. Kept false until
  /// integration + on-device tests verify it actually works.
  final bool enabledByDefault;

  /// True only for a licence that explicitly permits commercial/paid use.
  final bool commerciallyCleared;

  bool get isNonCommercial => license == HfLicense.nonCommercial;
  bool get licenseUnknown => license == HfLicense.unknown;

  String get licenseLabel => switch (license) {
    HfLicense.commercial => 'commercial-friendly',
    HfLicense.nonCommercial => 'non-commercial',
    HfLicense.unknown => 'license unknown',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'task': task.name,
    'license': license.name,
    'licenseUrl': licenseUrl,
    'note': note,
    'supportsSpeed': supportsSpeed,
    'supportsVoice': supportsVoice,
    'enabledByDefault': enabledByDefault,
    'commerciallyCleared': commerciallyCleared,
    'supportedSourceLanguages': supportedSourceLanguages.map((l) => l.iso6391).toList(),
    'supportedTargetLanguages': supportedTargetLanguages.map((l) => l.iso6391).toList(),
  };
}

/// Backend `/api/hf/status` payload.
class HfBackendStatus {
  const HfBackendStatus({
    required this.configured,
    required this.requireAuth,
    required this.allowedModels,
    required this.note,
  });

  final bool configured;
  final bool requireAuth;
  final List<String> allowedModels;
  final String note;

  factory HfBackendStatus.fromMap(Map<String, dynamic> m) => HfBackendStatus(
    configured: m['configured'] == true,
    requireAuth: m['requireAuth'] == true,
    allowedModels: m['models'] is List
        ? m['models']!.whereType<String>().toList()
        : const [],
    note: m['note'] as String? ?? '',
  );
}