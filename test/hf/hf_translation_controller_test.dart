import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/feature/subtitles/hf/hf_translation_controller.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';
import 'package:pocket_studio/media/subtitle-engine/hf_translation_service.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

import 'fake_hf_transport.dart';

class _TestLocations extends FileLocations {
  _TestLocations(this.dir);
  final Directory dir;
  @override
  Future<Directory> output() async => dir;
  @override
  Future<Directory> renderOutput() async => dir;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hf_translate_ctrl');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  HfTranslationController make(FakeHfTransport transport) => HfTranslationController(
    service: HfTranslationService(
      client: transport,
      retry: const HfRetryPolicy(maxAttempts: 2, baseDelay: Duration(milliseconds: 1)),
    ),
    locations: _TestLocations(tempDir),
  );

  test('init marks NC warning and picks a translation model', () async {
    final controller = make(FakeHfTransport());
    await controller.init();
    expect(controller.state.phase, HfTranslationPhase.ready);
    expect(controller.state.backendChecked, isTrue);
    expect(controller.state.modelId, 'facebook/nllb-200-distilled-600M');
    expect(controller.state.licenseWarning, contains('non-commercial'));
  });

  test('init surfaces the not-configured state when the backend has no URL', () async {
    final controller = HfTranslationController(
      service: HfTranslationService(client: FakeHfTransport(configured: false)),
      locations: _TestLocations(tempDir),
    );
    await controller.init();
    expect(controller.state.phase, HfTranslationPhase.error);
    expect(controller.state.error, contains('HF_BACKEND_URL'));
  });

  test('translateSrt writes a translated SRT and keeps output state', () async {
    final transport = FakeHfTransport()
      ..translations.addAll(['မင်္ဂလာပါ', 'နောက်ဆုံး']);
    final controller = make(transport);
    await controller.init();
    final ok = await controller.translateSrt(
      const SubtitleDocument(cues: [
        SubtitleCue(index: 1, startMs: 0, endMs: 1000, text: 'Hello'),
        SubtitleCue(index: 2, startMs: 1000, endMs: 2000, text: 'Final'),
      ]),
    );
    expect(ok, isTrue);
    expect(controller.state.phase, HfTranslationPhase.done);
    expect(controller.state.outputPath, isNotNull);
    final file = File(controller.state.outputPath!);
    expect(file.existsSync(), isTrue);
    final saved = await file.readAsString();
    expect(saved, contains('မင်္ဂလာပါ'));
    // Timestamps survive verbatim in the exported SRT.
    expect(saved, contains('00:00:00,000 --> 00:00:01,000'));
    expect(saved, contains('00:00:01,000 --> 00:00:02,000'));
  });

  test('translateSrt surfaces a backend error and does not crash', () async {
    final controller = make(
      FakeHfTransport()
        ..throwError = const HfException(HfErrorKind.modelUnavailable, 'gone'),
    );
    await controller.init();
    final ok = await controller.translateSrt(
      const SubtitleDocument(cues: [
        SubtitleCue(index: 1, startMs: 0, endMs: 1000, text: 'Hello'),
      ]),
    );
    expect(ok, isFalse);
    expect(controller.state.phase, HfTranslationPhase.error);
  });
}