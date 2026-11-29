import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';
import 'package:pocket_studio/media/audio-processing/hf_tts_service.dart';

import 'fake_hf_transport.dart';

void main() {
  late FakeHfTransport transport;
  late HfTtsService service;

  setUp(() {
    transport = FakeHfTransport();
    service = HfTtsService(
      client: transport,
      retry: const HfRetryPolicy(maxAttempts: 2, baseDelay: Duration(milliseconds: 1)),
    );
  });

  group('synthesize', () {
    test('returns audio bytes and mime type', () async {
      transport.audioMime = 'audio/mpeg';
      transport.audioBytes = [9, 9, 9];
      final audio = await service.synthesize(
        model: HfModelRegistry.mmsTtsMya,
        text: 'မင်္ဂလာပါ',
        language: HfLanguageCodes.burmese,
      );
      expect(audio.bytes, [9, 9, 9]);
      expect(audio.mimeType, 'audio/mpeg');
      expect(transport.calls.single['accept'], contains('audio'));
    });

    test('rejects empty text', () async {
      await expectLater(
        service.synthesize(model: HfModelRegistry.mmsTtsMya, text: '   '),
        throwsA(isA<HfException>()),
      );
    });

    test('rejects oversized input', () async {
      final long = 'x' * (HfModelRegistry.mmsTtsMya.maxInputChars + 1);
      await expectLater(
        service.synthesize(model: HfModelRegistry.mmsTtsMya, text: long),
        throwsA(isA<HfException>()
            .having((e) => e.kind, 'kind', HfErrorKind.inputTooLarge)),
      );
      expect(transport.calls, isEmpty);
    });

    test('rejects speed when the model does not support it', () async {
      await expectLater(
        service.synthesize(
          model: HfModelRegistry.mmsTtsMya,
          text: 'hi',
          speed: 1.5,
        ),
        throwsA(isA<HfException>()
            .having((e) => e.kind, 'kind', HfErrorKind.invalidConfig)),
      );
      expect(transport.calls, isEmpty);
    });

    test('maps a non-audio 200 response to upstreamRejected', () async {
      transport.audioMime = 'application/json';
      transport.audioBytes = [];
      await expectLater(
        service.synthesize(model: HfModelRegistry.mmsTtsMya, text: 'hi'),
        throwsA(isA<HfException>()
            .having((e) => e.kind, 'kind', HfErrorKind.upstreamRejected)),
      );
    });

    test('throws for a non-TTS model', () async {
      await expectLater(
        service.synthesize(model: HfModelRegistry.nllb200Distilled600M, text: 'hi'),
        throwsA(isA<HfException>()),
      );
    });
  });
}