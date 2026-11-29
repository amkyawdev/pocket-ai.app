import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_language_codes.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_model_registry.dart';
import 'package:pocket_studio/media/audio-processing/hf_tts_service.dart';

enum HfTtsPhase { idle, checking, ready, synthesizing, done, error, cancelled }

class HfTtsState {
  const HfTtsState({
    this.phase = HfTtsPhase.idle,
    this.backendStatus,
    this.backendChecked = false,
    this.modelId,
    this.language = 'my',
    this.speed = 1.0,
    this.outputPath,
    this.audioMime,
    this.error,
    this.licenseWarning,
  });

  final HfTtsPhase phase;
  final HfBackendStatus? backendStatus;
  final bool backendChecked;
  final String? modelId;
  final String language;
  final double speed;
  final String? outputPath;
  final String? audioMime;
  final String? error;
  final String? licenseWarning;

  bool get synthesizing => phase == HfTtsPhase.synthesizing;

  HfTtsState copyWith({
    HfTtsPhase? phase,
    HfBackendStatus? backendStatus,
    bool clearBackend = false,
    bool? backendChecked,
    String? modelId,
    String? language,
    double? speed,
    String? outputPath,
    bool clearOutput = false,
    String? audioMime,
    String? error,
    bool clearError = false,
    String? licenseWarning,
    bool clearWarning = false,
  }) => HfTtsState(
    phase: phase ?? this.phase,
    backendStatus: clearBackend ? null : (backendStatus ?? this.backendStatus),
    backendChecked: backendChecked ?? this.backendChecked,
    modelId: modelId ?? this.modelId,
    language: language ?? this.language,
    speed: speed ?? this.speed,
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    audioMime: audioMime ?? this.audioMime,
    error: clearError ? null : (error ?? this.error),
    licenseWarning: clearWarning ? null : (licenseWarning ?? this.licenseWarning),
  );
}

/// Synthesizes speech through the backend HF proxy and saves it as a local
/// audio file. Burmese/English only where the selected model supports them;
/// speed/voice only where the model advertises support.
class HfTtsController extends StateNotifier<HfTtsState> {
  HfTtsController({
    required HfTtsService service,
    required FileLocations locations,
  }) : _service = service,
       _locations = locations,
       super(const HfTtsState());

  final HfTtsService _service;
  final FileLocations _locations;
  bool _cancelled = false;

  Future<void> init() async {
    if (state.backendChecked) return;
    if (!_service.client.isConfigured) {
      state = state.copyWith(
        phase: HfTtsPhase.error,
        backendChecked: true,
        error: 'No Hugging Face backend URL configured. Build with '
            '--dart-define=HF_BACKEND_URL=https://<worker>',
      );
      return;
    }
    state = state.copyWith(phase: HfTtsPhase.checking);
    try {
      final status = await _service.client.status();
      final candidates = HfModelRegistry.restrictedTo(
        HfTask.textToSpeech,
        status.allowedModels,
      );
      final selected = candidates.isNotEmpty
          ? candidates.first
          : HfModelRegistry.mmsTtsMya;
      state = state.copyWith(
        phase: HfTtsPhase.ready,
        backendStatus: status,
        backendChecked: true,
        modelId: selected.id,
        licenseWarning: _warningFor(selected),
      );
    } on HfException catch (e) {
      state = state.copyWith(
        phase: HfTtsPhase.error,
        backendChecked: true,
        error: 'Provider check failed: ${e.message}',
      );
    } catch (e) {
      state = state.copyWith(
        phase: HfTtsPhase.error,
        backendChecked: true,
        error: 'Provider check failed: $e',
      );
    }
  }

  void setModel(String modelId) {
    final effective =
        HfModelRegistry.byId(modelId) ??
        HfModelRegistry.byId(state.modelId ?? '');
    state = state.copyWith(
      modelId: effective?.id ?? modelId,
      licenseWarning: effective == null ? null : _warningFor(effective),
    );
  }

  void setLanguage(String language) =>
      state = state.copyWith(language: language);

  void setSpeed(double speed) => state = state.copyWith(speed: speed);

  void cancel() {
    _cancelled = true;
  }

  Future<bool> synthesize(String text) async {
    final model = HfModelRegistry.byId(state.modelId ?? '');
    final language = HfLanguageCodes.resolve(state.language);
    if (model == null || language == null) {
      return _fail('Select a model and a valid language first.');
    }
    if (state.synthesizing) return false;
    _cancelled = false;
    state = state.copyWith(
      phase: HfTtsPhase.synthesizing,
      clearOutput: true,
      clearError: true,
    );
    try {
      final speed = state.speed == 1.0 ? null : state.speed;
      final audio = await _service.synthesize(
        model: model,
        text: text,
        language: language,
        speed: speed,
        isCancelled: () => _cancelled,
      );
      if (_cancelled || !mounted) {
        state = state.copyWith(phase: HfTtsPhase.cancelled);
        return false;
      }
      final path = await _saveAudio(audio.bytes, audio.mimeType, model);
      state = state.copyWith(
        phase: HfTtsPhase.done,
        outputPath: path,
        audioMime: audio.mimeType,
      );
      return true;
    } on HfException catch (e) {
      return _fail(e.message);
    } catch (e) {
      return _fail('Synthesis failed: $e');
    }
  }

  Future<String> _saveAudio(List<int> bytes, String mime, HfModelSpec model) async {
    final dir = await _locations.renderOutput();
    final ext = switch (mime) {
      'audio/wav' || 'audio/x-wav' => 'wav',
      'audio/ogg' => 'ogg',
      _ => 'mp3',
    };
    final safe = model.id.split('/').last.replaceAll(RegExp(r'[^\w]+'), '_');
    final path =
        '${dir.path}/hf_tts_${safe}_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  bool _fail(String message) {
    state = state.copyWith(phase: HfTtsPhase.error, error: message);
    return false;
  }

  static String? _warningFor(HfModelSpec m) {
    if (m.licenseUnknown) {
      return '${m.id} has an unknown licence. Treat it as all-rights-reserved.';
    }
    if (m.isNonCommercial) {
      return '${m.id} is non-commercial (CC-BY-NC-4.0). Not cleared for '
          'commercial/paid use; quality/availability unverified.';
    }
    return null;
  }
}