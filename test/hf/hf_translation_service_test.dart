import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';
import 'package:pocket_studio/media/subtitle-engine/hf_translation_service.dart';
import 'package:pocket_studio/media/subtitle-engine/translation_chunker.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

import 'fake_hf_transport.dart';

void main() {
  late FakeHfTransport transport;
  late HfTranslationService service;

  setUp(() {
    transport = FakeHfTransport();
    service = HfTranslationService(
      client: transport,
      retry: const HfRetryPolicy(maxAttempts: 3, baseDelay: Duration(milliseconds: 1)),
    );
  });

  group('translateUnits', () {
    test('translates units 1:1 in source order', () async {
      transport.translations.addAll(['မင်္ဂလာပါ', 'သွားကြစို့']);
      final units = const [
        TextUnit(order: 0, text: 'Hello'),
        TextUnit(order: 1, text: 'Let’s go'),
      ];
      final result = await service.translateUnits(
        model: HfModelRegistry.nllb200Distilled600M,
        units: units,
        source: HfLanguageCodes.english,
        target: HfLanguageCodes.burmese,
      );
      expect(result, ['မင်္ဂလာပါ', 'သွားကြစို့']);
      expect(transport.calls, hasLength(2));
      expect(transport.calls[0]['inputs'], 'Hello');
    });

    test('sends NLLB FLORES src/tgt parameters', () async {
      transport.translations.add('x');
      await service.translateUnits(
        model: HfModelRegistry.nllb200Distilled600M,
        units: const [TextUnit(order: 0, text: 'Hello')],
        source: HfLanguageCodes.english,
        target: HfLanguageCodes.burmese,
      );
      final params = transport.calls.single['parameters'] as Map;
      expect(params['src_lang'], 'eng_Latn');
      expect(params['tgt_lang'], 'mya_Mymr');
    });

    test('reports chunk progress', () async {
      transport.translations.addAll(['a', 'b', 'c']);
      final events = <(int, int)>[];
      await service.translateUnits(
        model: HfModelRegistry.nllb200Distilled600M,
        units: const [
          TextUnit(order: 0, text: 'one'),
          TextUnit(order: 1, text: 'two'),
          TextUnit(order: 2, text: 'three'),
        ],
        source: HfLanguageCodes.english,
        target: HfLanguageCodes.burmese,
        onProgress: (done, total) => events.add((done, total)),
      );
      expect(events, [(1, 3), (2, 3), (3, 3)]);
    });

    test('throws cancelled when cancelled before a chunk', () async {
      expect(
        () => service.translateUnits(
          model: HfModelRegistry.nllb200Distilled600M,
          units: const [TextUnit(order: 0, text: 'Hello')],
          source: HfLanguageCodes.english,
          target: HfLanguageCodes.burmese,
          isCancelled: () => true,
        ),
        throwsA(isA<HfException>().having((e) => e.kind, 'kind', HfErrorKind.cancelled)),
      );
    });

    test('throws invalidConfig for unsupported language pair', () async {
      const french = HfLanguage(
        iso6391: 'fr',
        iso6393: 'fra',
        flores: 'fra_Latn',
        name: 'French',
      );
      await expectLater(
        service.translateUnits(
          model: HfModelRegistry.nllb200Distilled600M,
          units: const [TextUnit(order: 0, text: 'x')],
          source: HfLanguageCodes.english,
          target: french,
        ),
        throwsA(
          isA<HfException>().having(
            (e) => e.kind,
            'kind',
            HfErrorKind.invalidConfig,
          ),
        ),
      );
    });

    test('retries transient failures then succeeds', () async {
      transport.translations.add('retried');
      transport.transientFailuresQueue.addAll([HfErrorKind.modelLoading]);
      final result = await service.translateUnits(
        model: HfModelRegistry.nllb200Distilled600M,
        units: const [TextUnit(order: 0, text: 'Hello')],
        source: HfLanguageCodes.english,
        target: HfLanguageCodes.burmese,
      );
      expect(result.single, 'retried');
      expect(transport.calls, hasLength(2));
    });

    test('does not retry permanent errors', () async {
      transport.throwError = const HfException(HfErrorKind.authFailed, 'bad token');
      await expectLater(
        service.translateUnits(
          model: HfModelRegistry.nllb200Distilled600M,
          units: const [TextUnit(order: 0, text: 'Hello')],
          source: HfLanguageCodes.english,
          target: HfLanguageCodes.burmese,
        ),
        throwsA(isA<HfException>()),
      );
      expect(transport.calls, hasLength(1));
    });
  });

  group('translateSrt', () {
    test('preserves cue ids and timestamps exactly', () async {
      transport.translations.addAll(['မင်္ဂလာပါ', 'နောက်တစ်ခုလား']);
      final doc = SubtitleDocument(cues: const [
        SubtitleCue(index: 1, startMs: 0, endMs: 1000, text: 'Hello'),
        SubtitleCue(index: 4, startMs: 2500, endMs: 3400, text: 'Next?'),
      ]);
      final translated = await service.translateSrt(
        model: HfModelRegistry.nllb200Distilled600M,
        document: doc,
        source: HfLanguageCodes.english,
        target: HfLanguageCodes.burmese,
      );
      expect(translated.cues, hasLength(2));
      final first = translated.cues[0];
      expect(first.index, 1);
      expect(first.startMs, 0);
      expect(first.endMs, 1000);
      expect(first.translation, 'မင်္ဂလာပါ');
      final second = translated.cues[1];
      expect(second.index, 4);
      expect(second.startMs, 2500);
      expect(second.endMs, 3400);
      expect(second.translation, 'နောက်တစ်ခုလား');
    });

    test('leaves empty cues untranslated without breaking order', () async {
      transport.translations.add('translated');
      final doc = SubtitleDocument(cues: const [
        SubtitleCue(index: 1, startMs: 0, endMs: 500, text: ''),
        SubtitleCue(index: 2, startMs: 500, endMs: 1000, text: 'Hi'),
      ]);
      final translated = await service.translateSrt(
        model: HfModelRegistry.nllb200Distilled600M,
        document: doc,
        source: HfLanguageCodes.english,
        target: HfLanguageCodes.burmese,
      );
      expect(translated.cues[0].translation, isNull);
      expect(translated.cues[1].translation, 'translated');
    });
  });
}