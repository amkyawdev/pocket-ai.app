import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/storage/file_locations.dart';
import 'package:pocket_studio/core/storage/json_file_store.dart';
import 'package:pocket_studio/data/render_history/render_history_repository.dart';
import 'package:pocket_studio/features/media_engine/media_engine_controller.dart';
import 'package:pocket_studio/services/media_engine/export_config.dart';
import 'package:pocket_studio/services/media_engine/media_engine_models.dart';
import 'package:pocket_studio/services/media_engine/media_engine_platform_api.dart';

class _TestLocations extends FileLocations {
  _TestLocations(this.dir);
  final Directory dir;
  @override
  Future<Directory> output() async => dir;
  @override
  Future<Directory> renderOutput() async => dir;
}

class FakeMediaEngineApi implements MediaEnginePlatformApi {
  FakeMediaEngineApi({MediaInfo? mediaInfo}) : mediaInfo = mediaInfo ?? const MediaInfo(
    uri: 'file:///in.mp4',
    durationMs: 12000,
    width: 1280,
    height: 720,
    rotationDegrees: 0,
    container: 'video/mp4',
    tracks: [],
    hasVideo: true,
    hasAudio: false,
  );

  final MediaInfo mediaInfo;
  final _events = StreamController<MediaEngineJob>.broadcast();

  String? startedNativeJobId;
  ExportConfig? lastConfig;
  String? cancelledJobId;
  Object? startError;
  MediaEngineJob? cancelledPayload;
  bool autoComplete = true;
  String outputPath = '/test/output.mp4';

  static const capabilities = MediaEngineCapabilities(
    platform: 'android',
    media3Version: '1.9.4',
    deviceSdkInt: 34,
    videoEncoders: ['video/avc'],
    videoDecoders: ['video/avc'],
    audioEncoders: ['audio/mp4a-latm'],
    audioDecoders: ['audio/mp4a-latm'],
    avc: CodecSnapshot(mimeType: 'video/avc', available: true, hardware: true, software: false, maxWidth: 4096, maxHeight: 4096, maxFps: 60),
    aac: CodecSnapshot(mimeType: 'audio/mp4a-latm', available: true, hardware: true, software: false, maxWidth: -1, maxHeight: -1, maxFps: -1),
  );

  @override
  bool get isSupported => true;

  @override
  Future<MediaEngineCapabilities> getCapabilities() async => capabilities;

  @override
  Future<MediaInfo> inspectMedia(String uri) async => mediaInfo;

  @override
  Future<String> startExport(ExportConfig config) async {
    if (startError != null) throw startError!;
    lastConfig = config;
    startedNativeJobId = 'native_1';
    if (autoComplete) {
      unawaited(Future<void>.delayed(
        const Duration(milliseconds: 5),
        () => emit(MediaEngineJob(
          jobId: startedNativeJobId!,
          status: MediaEngineJobStatus.done,
          progress: 1,
          outputPath: config.outputPath,
          validation: const OutputValidation(ok: true, path: '/test/output.mp4'),
        )),
      ));
    }
    return startedNativeJobId!;
  }

  @override
  Future<void> cancelExport(String jobId) async {
    cancelledJobId = jobId;
    if (cancelledPayload != null) {
      unawaited(Future<void>.delayed(
        const Duration(milliseconds: 5),
        () => emit(cancelledPayload!),
      ));
    }
  }

  @override
  Future<MediaEngineJob> getExportStatus(String jobId) async =>
      MediaEngineJob(jobId: jobId, status: MediaEngineJobStatus.running, progress: 0.5);

  @override
  Stream<MediaEngineJob> events() => _events.stream;

  void emit(MediaEngineJob job) {
    if (!_events.isClosed) _events.add(job);
  }
}

void main() {
  late Directory tempDir;
  late RenderHistoryRepository history;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('media_engine_test');
    history = RenderHistoryRepository(JsonFileStore(() async => tempDir));
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  MediaEngineController makeController(FakeMediaEngineApi api) => MediaEngineController(
    api: api,
    history: history,
    locations: _TestLocations(tempDir),
    pollInterval: const Duration(hours: 1), // disable poll fallback in tests
  );

  test('init loads capabilities', () async {
    final controller = makeController(FakeMediaEngineApi());
    await controller.init();
    expect(controller.state.capabilities?.h264Supported, isTrue);
    expect(controller.state.capabilities?.media3Version, '1.9.4');
  });

  test('selectInput moves to ready and produces even dimensions', () async {
    final controller = makeController(FakeMediaEngineApi());
    await controller.selectInput('/tmp/in.mp4');
    expect(controller.state.phase, MediaEnginePhase.ready);
    expect(controller.state.inputUri, '/tmp/in.mp4');
    expect(controller.state.width, 1280);
    expect(controller.state.height, 720);
    expect(controller.state.mediaInfo?.durationMs, 12000);
  });

  test('selectInput error surfaces honestly', () async {
    // force inspect failure
    final erroring = _FailingApi();
    final c2 = MediaEngineController(api: erroring, history: history, locations: _TestLocations(tempDir));
    await c2.selectInput('/bad.mp4');
    expect(c2.state.phase, MediaEnginePhase.idle);
    expect(c2.state.error, isNotNull);
  });

  test('selectInput rounds odd source width up to even', () async {
    final api = FakeMediaEngineApi(
      mediaInfo: const MediaInfo(
        uri: 'file:///in.mp4',
        durationMs: 1000,
        width: 1919,
        height: 1081,
        rotationDegrees: 0,
        container: 'mp4',
        tracks: [],
        hasVideo: true,
        hasAudio: false,
      ),
    );
    final controller = makeController(api);
    await controller.selectInput('/in.mp4');
    expect(controller.state.width, 1920);
    expect(controller.state.height, 1082);
  });

  test('export succeeds, records history and validates output', () async {
    final controller = makeController(FakeMediaEngineApi());
    await controller.selectInput('/in.mp4');
    await controller.export();
    expect(controller.state.phase, MediaEnginePhase.done);
    expect(controller.state.validation?.ok, isTrue);
    expect(controller.state.progress, 1);
    final entries = await history.list();
    expect(entries, hasLength(1));
    expect(entries.first.status, RenderHistoryEntry.statusDone);
    expect(entries.first.inputRef, 'in.mp4');
  });

  test('export that fails to start leaves error state and history', () async {
    final api = FakeMediaEngineApi();
    api.startError = const MediaEngineException(MediaEngineErrorCode.noInput, 'no input');
    final controller = makeController(api);
    await controller.selectInput('/in.mp4');
    await controller.export();
    expect(controller.state.phase, MediaEnginePhase.error);
    expect(controller.state.error, contains('no_input'));
    final entries = await history.list();
    expect(entries.first.status, RenderHistoryEntry.statusError);
  });

  test('cancel produces cancelled phase and history', () async {
    final api = FakeMediaEngineApi();
    api.autoComplete = false;
    api.cancelledPayload = MediaEngineJob(
      jobId: 'native_1',
      status: MediaEngineJobStatus.cancelled,
      progress: 0.5,
    );
    final controller = makeController(api);
    await controller.selectInput('/in.mp4');
    final future = controller.export();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.state.phase, MediaEnginePhase.exporting);
    await controller.cancel();
    await future;
    expect(controller.state.phase, MediaEnginePhase.cancelled);
    expect(api.cancelledJobId, 'native_1');
    final entries = await history.list();
    expect(entries.first.status, RenderHistoryEntry.statusCancelled);
  });

  test('invalid trim config is rejected locally without touching native', () async {
    final api = FakeMediaEngineApi();
    final controller = makeController(api);
    await controller.selectInput('/in.mp4');
    controller.updateTrim(startMs: 8000, endMs: 3000);
    await controller.export();
    expect(controller.state.phase, MediaEnginePhase.ready);
    expect(controller.state.error, isNotNull);
    expect(api.lastConfig, isNull);
  });

  test('refreshing history surfaces persisted entries', () async {
    final controller = makeController(FakeMediaEngineApi());
    await history.record(RenderHistoryEntry(
      jobId: 'job1',
      inputRef: 'x.mp4',
      config: const {},
      status: RenderHistoryEntry.statusDone,
      createdAt: DateTime(2026, 1, 1),
    ));
    await controller.refreshHistory();
    expect(controller.state.history, hasLength(1));
  });
}

class _FailingApi implements MediaEnginePlatformApi {
  @override
  bool get isSupported => true;

  @override
  Future<MediaEngineCapabilities> getCapabilities() async =>
      throw const MediaEngineException(MediaEngineErrorCode.internal, 'nope');

  @override
  Future<MediaInfo> inspectMedia(String uri) async =>
      throw const MediaEngineException(MediaEngineErrorCode.invalidUri, 'bad uri');

  @override
  Future<String> startExport(ExportConfig config) async =>
      throw const MediaEngineException(MediaEngineErrorCode.exportFailed, 'x');

  @override
  Future<void> cancelExport(String jobId) async {}

  @override
  Future<MediaEngineJob> getExportStatus(String jobId) async =>
      MediaEngineJob(jobId: jobId, status: MediaEngineJobStatus.notFound, progress: 0);

  @override
  Stream<MediaEngineJob> events() => const Stream.empty();
}