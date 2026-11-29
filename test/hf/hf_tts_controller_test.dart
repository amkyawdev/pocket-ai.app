import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/feature/subtitles/hf/hf_tts_controller.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';
import 'package:pocket_studio/media/audio-processing/hf_tts_service.dart';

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
    tempDir = await Directory.systemTemp.createTemp('hf_tts_ctrl');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  HfTtsController make(FakeHfTransport transport) => HfTtsController(
    service: HfTtsService(
      client: transport,
      retry: const HfRetryPolicy(maxAttempts: 2, baseDelay: Duration(milliseconds: 1)),
    ),
    locations: _TestLocations(tempDir),
  );

  test('init picks a Burmese TTS model and warns about its licence', () async {
    final controller = make(FakeHfTransport());
    await controller.init();
    expect(controller.state.phase, HfTtsPhase.ready);
    expect(controller.state.backendChecked, isTrue);
    expect(controller.state.modelId, isNotNull);
    expect(controller.state.licenseWarning, isNotNull);
  });

  test('init surfaces a missing backend configuration', () async {
    final controller = HfTtsController(
      service: HfTtsService(client: FakeHfTransport(configured: false)),
      locations: _TestLocations(tempDir),
    );
    await controller.init();
    expect(controller.state.phase, HfTtsPhase.error);
    expect(controller.state.error, contains('HF_BACKEND_URL'));
  });

  test('synthesize writes an audio file and reports the path', () async {
    final transport = FakeHfTransport()
      ..audioMime = 'audio/mpeg'
      ..audioBytes = [1, 2, 3, 4];
    final controller = make(transport);
    await controller.init();
    final ok = await controller.synthesize('မင်္ဂလာပါ');
    expect(ok, isTrue);
    expect(controller.state.phase, HfTtsPhase.done);
    expect(controller.state.outputPath, isNotNull);
    final file = File(controller.state.outputPath!);
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), 4);
  });

  test('synthesize surfaces the selected model error', () async {
    final transport = FakeHfTransport()
      ..throwError = const HfException(HfErrorKind.modelUnavailable, 'gone');
    final controller = make(transport);
    await controller.init();
    final ok = await controller.synthesize('hello');
    expect(ok, isFalse);
    expect(controller.state.phase, HfTtsPhase.error);
  });
}