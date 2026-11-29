import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';

/// Configurable provider registry for Hugging Face models.
///
/// - Model IDs, task type, language support, input limits, timeouts, licence
///   class and availability status live here.
/// - `enabledByDefault` is false for every model until integration and on-device
///   tests verify it on a real inference route. Nothing here claims a model is
///   free/unlimited.
/// - API/model-specific request shaping lives in the adapters
///   (`hf_translation_service.dart`, `hf_tts_service.dart`), not here.
abstract final class HfModelRegistry {
  static final nllb200Distilled600M = HfModelSpec(
    id: 'facebook/nllb-200-distilled-600M',
    task: HfTask.translation,
    license: HfLicense.nonCommercial,
    licenseUrl: 'https://huggingface.co/facebook/nllb-200-distilled-600M',
    note:
        'CC-BY-NC-4.0 (non-commercial). Supports Burmese <-> English via '
        'FLORES-200 codes. Only use it where non-commercial usage is allowed.',
    supportedSourceLanguages: const [
      HfLanguageCodes.english,
      HfLanguageCodes.burmese,
    ],
    supportedTargetLanguages: const [
      HfLanguageCodes.english,
      HfLanguageCodes.burmese,
    ],
    maxInputChars: 4000,
    timeout: const Duration(seconds: 120),
    enabledByDefault: false,
    commerciallyCleared: false,
  );

  static final mmsTtsMya = HfModelSpec(
    id: 'facebook/mms-tts-mya',
    task: HfTask.textToSpeech,
    license: HfLicense.nonCommercial,
    licenseUrl: 'https://huggingface.co/facebook/mms-tts-mya',
    note:
        'CC-BY-NC-4.0 (non-commercial) per the model card. Burmese TTS. '
        'Quality/availability are NOT verified until tested.',
    supportedTargetLanguages: const [HfLanguageCodes.burmese],
    supportedSourceLanguages: const [HfLanguageCodes.burmese],
    maxInputChars: 2000,
    timeout: const Duration(seconds: 120),
    enabledByDefault: false,
    commerciallyCleared: false,
  );

  static final ttsMmsBurmeseKyaw = HfModelSpec(
    id: 'vertaxyu/TTS_MMS_Burmese_Kyaw',
    task: HfTask.textToSpeech,
    license: HfLicense.unknown,
    licenseUrl: 'https://huggingface.co/vertaxyu/TTS_MMS_Burmese_Kyaw',
    note:
        'License unknown (no tag on the model card; 12 downloads). Treat as '
        '"all rights reserved" until the rightsholder states otherwise. Not '
        'enabled by default.',
    supportedTargetLanguages: const [HfLanguageCodes.burmese],
    supportedSourceLanguages: const [HfLanguageCodes.burmese],
    maxInputChars: 800,
    timeout: const Duration(seconds: 90),
    enabledByDefault: false,
    commerciallyCleared: false,
  );

  static final voxCpm2BurmeseOnnx = HfModelSpec(
    id: 'zinooko/VoxCPM2-Burmese-TTS-ONNX',
    task: HfTask.textToSpeech,
    license: HfLicense.unknown,
    licenseUrl: 'https://huggingface.co/zinooko/VoxCPM2-Burmese-TTS-ONNX',
    note:
        'License unknown (no tag). ONNX export; inference-provider '
        'compatibility is unverified. Not enabled by default.',
    supportedTargetLanguages: const [HfLanguageCodes.burmese],
    supportedSourceLanguages: const [HfLanguageCodes.burmese],
    maxInputChars: 800,
    timeout: const Duration(seconds: 90),
    enabledByDefault: false,
    commerciallyCleared: false,
  );

  static final List<HfModelSpec> all = [
    nllb200Distilled600M,
    mmsTtsMya,
    ttsMmsBurmeseKyaw,
    voxCpm2BurmeseOnnx,
  ];

  static List<HfModelSpec> forTask(HfTask task) =>
      all.where((m) => m.task == task).toList();

  static HfModelSpec? byId(String id) {
    for (final m in all) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Default selected model id for a task (only those verified/enabled would
  /// be returned; none are today, so a candidate is returned with a warning).
  static String defaultModelIdFor(HfTask task) {
    final list = forTask(task);
    final enabled = list.where((m) => m.enabledByDefault).toList();
    final selected = (enabled.isNotEmpty ? enabled : list).first;
    return selected.id;
  }

  /// Fallback chain for a task: preferred (enabled/commercial) to risky
  /// (unknown license). Unsupported/NC models are included but marked.
  static List<HfModelSpec> fallbackChain(HfTask task) {
    final list = forTask(task);
    final scored = list
        .map((m) => (m, m.enabledByDefault ? 0 : 2))
        .toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    return scored.map((e) => e.$1).toList();
  }

  /// Reacts to the backend allowlist: reorder/mark models that the server
  /// actually permits so the UI can prefer them.
  static List<HfModelSpec> restrictedTo(HfTask task, List<String> allowed) {
    final list = forTask(task);
    final allowedSet = allowed.toSet();
    if (allowedSet.isEmpty) return list;
    final keep = list.where((m) => allowedSet.contains(m.id)).toList();
    final others = list.where((m) => !allowedSet.contains(m.id)).toList();
    return [...keep, ...others];
  }
}