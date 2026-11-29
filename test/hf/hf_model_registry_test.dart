import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';

void main() {
  group('HfModelRegistry', () {
    test('catalog contains the evaluated candidates', () {
      final ids = HfModelRegistry.all.map((m) => m.id).toList();
      expect(ids, contains('facebook/nllb-200-distilled-600M'));
      expect(ids, contains('facebook/mms-tts-mya'));
      expect(ids, contains('vertaxyu/TTS_MMS_Burmese_Kyaw'));
      expect(ids, contains('zinooko/VoxCPM2-Burmese-TTS-ONNX'));
    });

    test('NLLB translation model flags non-commercial licence', () {
      final m = HfModelRegistry.nllb200Distilled600M;
      expect(m.task, HfTask.translation);
      expect(m.isNonCommercial, isTrue);
      expect(m.commerciallyCleared, isFalse);
      expect(m.enabledByDefault, isFalse, reason: 'never enabled until verified');
      expect(m.supportedTargetLanguages, hasLength(greaterThanOrEqualTo(2)));
    });

    test('Burmese TTS candidates are not enabled by default', () {
      for (final m in HfModelRegistry.forTask(HfTask.textToSpeech)) {
        expect(m.enabledByDefault, isFalse);
        final langs = m.supportedTargetLanguages.map((l) => l.iso6391).toSet();
        expect(langs, contains('my'));
      }
    });

    test('unknown-license models are flagged unknown', () {
      expect(HfModelRegistry.ttsMmsBurmeseKyaw.license, HfLicense.unknown);
      expect(HfModelRegistry.voxCpm2BurmeseOnnx.license, HfLicense.unknown);
      expect(HfModelRegistry.ttsMmsBurmeseKyaw.licenseUnknown, isTrue);
    });

    test('forTask filters by task type', () {
      final translation = HfModelRegistry.forTask(HfTask.translation);
      expect(translation.every((m) => m.task == HfTask.translation), isTrue);
      expect(translation, hasLength(1));
    });

    test('fallbackChain keeps order and never drops models', () {
      final chain = HfModelRegistry.fallbackChain(HfTask.textToSpeech);
      expect(chain, hasLength(3));
      expect(chain.toSet(), HfModelRegistry.forTask(HfTask.textToSpeech).toSet());
    });

    test('restrictedTo prefers allowlisted models', () {
      final restricted = HfModelRegistry.restrictedTo(
        HfTask.textToSpeech,
        ['facebook/mms-tts-mya'],
      );
      expect(restricted.first.id, 'facebook/mms-tts-mya');
      expect(restricted, hasLength(3));
    });

    test('restrictedTo ignores order when allowlist is empty', () {
      final list = HfModelRegistry.restrictedTo(HfTask.translation, const []);
      expect(list, hasLength(1));
    });
  });

  group('HfBackendStatus', () {
    test('parses configured state', () {
      final s = HfBackendStatus.fromMap({
        'configured': true,
        'requireAuth': false,
        'models': ['facebook/nllb-200-distilled-600M'],
        'note': '…',
      });
      expect(s.configured, isTrue);
      expect(s.allowedModels, contains('facebook/nllb-200-distilled-600M'));
    });
  });
}