import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';

void main() {
  group('HfLanguageCodes.resolve', () {
    test('resolves short and long codes', () {
      expect(HfLanguageCodes.resolve('en')?.iso6393, 'eng');
      expect(HfLanguageCodes.resolve('my')?.iso6393, 'mya');
      expect(HfLanguageCodes.resolve('eng')?.iso6391, 'en');
      expect(HfLanguageCodes.resolve('mya')?.iso6391, 'my');
    });

    test('resolves FLORES codes', () {
      expect(HfLanguageCodes.resolve('mya_Mymr')?.iso6391, 'my');
      expect(HfLanguageCodes.resolve('eng_Latn')?.iso6391, 'en');
    });

    test('returns null for unknown languages', () {
      expect(HfLanguageCodes.resolve('xx'), isNull);
      expect(HfLanguageCodes.resolve(''), isNull);
    });

    test('Burmese and English are recognized helpers', () {
      expect(HfLanguageCodes.burmese.isBurmese, isTrue);
      expect(HfLanguageCodes.burmese.isEnglish, isFalse);
      expect(HfLanguageCodes.english.isEnglish, isTrue);
    });
  });

  group('modelSupportsPair', () {
    test('nllb supports en->my and my->en', () {
      final model = HfModelRegistry.nllb200Distilled600M;
      expect(
        HfLanguageCodes.modelSupportsPair(model, HfLanguageCodes.english, HfLanguageCodes.burmese),
        isTrue,
      );
      expect(
        HfLanguageCodes.modelSupportsPair(model, HfLanguageCodes.burmese, HfLanguageCodes.english),
        isTrue,
      );
    });

    test('mms-tts-mya is not a translation model pair', () {
      expect(
        HfLanguageCodes.modelSupportsPair(
          HfModelRegistry.mmsTtsMya,
          HfLanguageCodes.english,
          HfLanguageCodes.burmese,
        ),
        isFalse,
      );
    });
  });

  group('floresOrIso', () {
    test('returns FLORES codes for known languages', () {
      expect(HfLanguageCodes.floresOrIso(HfLanguageCodes.english), 'eng_Latn');
      expect(HfLanguageCodes.floresOrIso(HfLanguageCodes.burmese), 'mya_Mymr');
    });
  });
}