import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/feature/history/render_history_repository.dart';
import 'package:pocket_studio/media/transformer/export_config.dart';
import 'package:pocket_studio/media/transformer/media_engine_models.dart';
import 'package:pocket_studio/media/transformer/media_engine_platform_api.dart';

enum MediaEnginePhase { idle, inspecting, ready, exporting, done, error, cancelled }

class MediaEngineUiState {
  const MediaEngineUiState({
    this.phase = MediaEnginePhase.idle,
    this.capabilities,
    this.mediaInfo,
    this.inputUri,
    this.trimStartMs = 0,
    this.trimEndMs = 0,
    this.width = 0,
    this.height = 0,
    this.progress = 0,
    this.jobId,
    this.outputPath,
    this.validation,
    this.error,
    this.history = const [],
    this.historyLoading = false,
    this.busy = false,
    this.burnInText = '',
    this.burnInFontSize = 48,
    this.burnInPosition = 0,
  });

  final MediaEnginePhase phase;
  final MediaEngineCapabilities? capabilities;
  final MediaInfo? mediaInfo;
  final String? inputUri;
  final int trimStartMs;
  final int trimEndMs;
  final int width;
  final int height;
  final double progress;
  final String? jobId;
  final String? outputPath;
  final OutputValidation? validation;
  final String? error;
  final List<RenderHistoryEntry> history;
  final bool historyLoading;
  final bool busy;

  /// Optional subtitle burned into the export via a Media3 effect overlay
  /// (OpenGL ES-composited). Empty = no burn-in.
  final String burnInText;
  final int burnInFontSize;

  /// 0 = bottom, 1 = center, 2 = top.
  final int burnInPosition;

  bool get exporting => phase == MediaEnginePhase.exporting;
  bool get hasBurnIn => burnInText.trim().isNotEmpty;

  MediaEngineUiState copyWith({
    MediaEnginePhase? phase,
    MediaEngineCapabilities? capabilities,
    bool clearCapabilities = false,
    MediaInfo? mediaInfo,
    bool clearMediaInfo = false,
    String? inputUri,
    bool clearInput = false,
    int? trimStartMs,
    int? trimEndMs,
    int? width,
    int? height,
    double? progress,
    String? jobId,
    bool clearJob = false,
    String? outputPath,
    bool clearOutput = false,
    OutputValidation? validation,
    bool clearValidation = false,
    String? error,
    bool clearError = false,
    List<RenderHistoryEntry>? history,
    bool? historyLoading,
    bool? busy,
    String? burnInText,
    int? burnInFontSize,
    int? burnInPosition,
  }) => MediaEngineUiState(
    phase: phase ?? this.phase,
    capabilities: clearCapabilities ? null : (capabilities ?? this.capabilities),
    mediaInfo: clearMediaInfo ? null : (mediaInfo ?? this.mediaInfo),
    inputUri: clearInput ? null : (inputUri ?? this.inputUri),
    trimStartMs: trimStartMs ?? this.trimStartMs,
    trimEndMs: trimEndMs ?? this.trimEndMs,
    width: width ?? this.width,
    height: height ?? this.height,
    progress: progress ?? this.progress,
    jobId: clearJob ? null : (jobId ?? this.jobId),
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    validation: clearValidation ? null : (validation ?? this.validation),
    error: clearError ? null : (error ?? this.error),
    history: history ?? this.history,
    historyLoading: historyLoading ?? this.historyLoading,
    busy: busy ?? this.busy,
    burnInText: burnInText ?? this.burnInText,
    burnInFontSize: burnInFontSize ?? this.burnInFontSize,
    burnInPosition: burnInPosition ?? this.burnInPosition,
  );
}

/// Drives the native media engine through inspect -> export -> done/error and
/// persists durable render history.
class MediaEngineController extends StateNotifier<MediaEngineUiState> {
  MediaEngineController({
    required MediaEnginePlatformApi api,
    required RenderHistoryRepository history,
    required FileLocations locations,
    this.pollInterval = const Duration(milliseconds: 400),
  }) : _api = api,
       _history = history,
       _locations = locations,
       super(const MediaEngineUiState());

  final MediaEnginePlatformApi _api;
  final RenderHistoryRepository _history;
  final FileLocations _locations;

  /// Status-poll fallback interval (keeps the flow testable without a live
  /// event channel).
  final Duration pollInterval;

  StreamSubscription<MediaEngineJob>? _eventsSub;

  /// Loads capabilities and history once.
  Future<void> init() async {
    if (state.capabilities == null) {
      try {
        final capabilities = await _api.getCapabilities();
        if (mounted) state = state.copyWith(capabilities: capabilities);
      } catch (e) {
        if (mounted) {
          state = state.copyWith(error: _friendlyMessage(e), clearCapabilities: true);
        }
      }
    }
    await refreshHistory();
  }

  Future<void> selectInput(String uri) async {
    state = state.copyWith(
      phase: MediaEnginePhase.inspecting,
      mediaInfo: null,
      outputPath: null,
      validation: null,
      clearError: true,
    );
    try {
      final info = await _api.inspectMedia(uri);
      if (!mounted) return;
      state = state.copyWith(
        phase: MediaEnginePhase.ready,
        inputUri: uri,
        mediaInfo: info,
        trimStartMs: 0,
        trimEndMs: 0,
        width: _evenOrZero(info.width),
        height: _evenOrZero(info.height),
        clearJob: true,
      );
    } catch (e) {
      if (mounted) {
        state = state.copyWith(phase: MediaEnginePhase.idle, error: _friendlyMessage(e));
      }
    }
  }

  void updateTrim({required int startMs, required int endMs}) {
    state = state.copyWith(trimStartMs: startMs, trimEndMs: endMs);
  }

  void updateOutputSize(int width, int height) {
    state = state.copyWith(width: width, height: height);
  }

  void updateBurnInText(String text) {
    state = state.copyWith(burnInText: text);
  }

  void updateBurnInPosition(int position) {
    state = state.copyWith(burnInPosition: position.clamp(0, 2));
  }

  void updateBurnInFontSize(int fontSize) {
    state = state.copyWith(burnInFontSize: fontSize.clamp(8, 200));
  }

  Future<void> export() async {
    if (state.exporting || !mounted) return;
    final input = state.inputUri;
    if (input == null) return;

    final ExportConfig config;
    try {
      config = ExportConfig.create(
        inputUri: ExportConfig.toUriInput(input),
        outputPath: await _nextOutputPath(),
        startMs: state.trimStartMs,
        endMs: state.trimEndMs,
        width: state.width,
        height: state.height,
        fps: 30,
        subtitleText: state.burnInText,
        subtitleFontSize: state.burnInFontSize,
        subtitlePosition: state.burnInPosition,
      );
    } catch (e) {
      state = state.copyWith(phase: MediaEnginePhase.ready, error: _friendlyMessage(e));
      return;
    }

    state = state.copyWith(
      phase: MediaEnginePhase.exporting,
      progress: 0,
      clearError: true,
      clearValidation: true,
    );

    final localJobId = 'pb_${DateTime.now().millisecondsSinceEpoch}';
    await _history.record(
      RenderHistoryEntry(
        jobId: localJobId,
        inputRef: config.inputRef,
        config: config.toBridgeMap(),
        outputPath: config.outputPath,
        createdAt: DateTime.now(),
      ),
    );

    try {
      final nativeJobId = await _api.startExport(config);
      if (!mounted) return;
      state = state.copyWith(jobId: nativeJobId, outputPath: config.outputPath);
      await _waitForJob(nativeJobId, jobId: localJobId, config: config);
    } catch (e) {
      final msg = _friendlyMessage(e);
      await _history.updateStatus(
        jobId: localJobId,
        status: RenderHistoryEntry.statusError,
        error: msg,
        finishedAt: DateTime.now(),
      );
      if (mounted) {
        state = state.copyWith(phase: MediaEnginePhase.error, error: msg, busy: false);
      }
    }
  }

  /// Waits for a terminal status via the event stream with a status-poll
  /// fallback so a missed native event cannot hang the UI.
  Future<void> _waitForJob(
    String nativeJobId, {
    required String jobId,
    required ExportConfig config,
  }) async {
    final completer = Completer<void>();
    MediaEngineJob? terminalJob;
    late StreamSubscription<MediaEngineJob> sub;
    late Timer timer;

    void finish(MediaEngineJob job) {
      if (completer.isCompleted) return;
      terminalJob = job;
      completer.complete();
    }

    sub = _api.events().listen((job) {
      if (job.jobId != nativeJobId) return;
      if (job.isActive) {
        if (mounted) state = state.copyWith(progress: job.progress);
      } else {
        sub.cancel();
        finish(job);
      }
    });
    _eventsSub = sub;

    timer = Timer.periodic(pollInterval, (_) async {
      final job = await _api.getExportStatus(nativeJobId);
      if (!job.isActive) {
        timer.cancel();
        sub.cancel();
        finish(job);
      } else if (mounted && job.progress > 0) {
        state = state.copyWith(progress: job.progress);
      }
    });

    await completer.future;
    timer.cancel();
    if (terminalJob != null) {
      await _handleTerminal(terminalJob!, jobId: jobId, config: config);
    }
  }

  Future<void> _handleTerminal(
    MediaEngineJob job, {
    required String jobId,
    required ExportConfig config,
  }) async {
    switch (job.status) {
      case MediaEngineJobStatus.done:
        final ok = job.validation?.ok ?? false;
        await _finishJob(
          jobId: jobId,
          status: ok ? RenderHistoryEntry.statusDone : RenderHistoryEntry.statusError,
          progress: 1,
          outputPath: job.outputPath ?? config.outputPath,
          error: ok ? null : 'Output validation failed.',
          errorCode: ok ? null : MediaEngineErrorCode.outputInvalid,
          validation: job.validation,
        );
      case MediaEngineJobStatus.error:
        await _finishJob(
          jobId: jobId,
          status: RenderHistoryEntry.statusError,
          progress: job.progress,
          error: job.error ?? 'Export failed.',
          errorCode: job.errorCode,
        );
      case MediaEngineJobStatus.cancelled:
        await _finishJob(
          jobId: jobId,
          status: RenderHistoryEntry.statusCancelled,
          progress: job.progress,
          outputPath: job.outputPath,
        );
      case MediaEngineJobStatus.running:
      case MediaEngineJobStatus.notFound:
        break;
    }
  }

  Future<void> _finishJob({
    required String jobId,
    required String status,
    required double progress,
    String? outputPath,
    String? error,
    String? errorCode,
    OutputValidation? validation,
  }) async {
    await _history.updateStatus(
      jobId: jobId,
      status: status,
      progress: progress,
      outputPath: outputPath,
      error: error,
      errorCode: errorCode,
      finishedAt: DateTime.now(),
    );
    if (!mounted) return;
    state = state.copyWith(
      phase: status == RenderHistoryEntry.statusDone
          ? MediaEnginePhase.done
          : status == RenderHistoryEntry.statusCancelled
              ? MediaEnginePhase.cancelled
              : MediaEnginePhase.error,
      progress: progress,
      outputPath: outputPath,
      validation: validation,
      error: error,
      busy: false,
      clearJob: true,
    );
    await refreshHistory();
  }

  Future<void> cancel() async {
    final jobId = state.jobId;
    if (jobId != null) {
      state = state.copyWith(busy: true);
      try {
        await _api.cancelExport(jobId);
      } catch (_) {
        // Native cancel is best-effort; the export stops shortly after.
      }
    }
  }

  Future<void> refreshHistory() async {
    if (state.historyLoading) return;
    state = state.copyWith(historyLoading: true);
    final entries = await _history.list();
    if (mounted) {
      state = state.copyWith(history: entries, historyLoading: false);
    }
  }

  Future<String> _nextOutputPath() async {
    final dir = await _locations.renderOutput();
    return '${dir.path}/pocket_studio_media_${DateTime.now().millisecondsSinceEpoch}.mp4';
  }

  static int _evenOrZero(int v) {
    if (v <= 0) return 0;
    return v.isEven ? v : v + 1;
  }

  String _friendlyMessage(Object e) {
    if (e is MediaEngineException) return '${e.message} (${e.code})';
    return 'Media engine error: $e';
  }

  @override
  void dispose() {
    _eventsSub?.cancel();
    super.dispose();
  }
}
