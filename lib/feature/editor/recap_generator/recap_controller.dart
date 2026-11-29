import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/core/database/json_file_store.dart';
import 'package:pocket_studio/domain/project/project_repository.dart';
import 'package:pocket_studio/domain/usecases/recap_service.dart';
import 'package:pocket_studio/domain/usecases/source_validator.dart';
import 'package:pocket_studio/core/model/recap_script.dart';

/// All state for the Generate Recap flow.
class RecapState {
  const RecapState({
    this.sourceType,
    this.sourceUrl,
    this.sourcePath,
    this.sourceFileName,
    this.sourceTranscript,
    this.title = '',
    this.language = 'en',
    this.error,
    this.script,
    this.generating = false,
    this.demoProgress = 0,
    this.lastDemo = false,
    this.projectId,
  });

  final RecapSourceType? sourceType;
  final String? sourceUrl;
  final String? sourcePath;
  final String? sourceFileName;
  final String? sourceTranscript;
  final String title;
  final String language;
  final String? error;
  final RecapScript? script;
  final bool generating;
  final double demoProgress;
  final bool lastDemo;
  final String? projectId;

  RecapSource? get source {
    final type = sourceType;
    if (type == null) return null;
    return switch (type) {
      RecapSourceType.youtube || RecapSourceType.tiktok => RecapSource(
        type: type,
        url: sourceUrl,
        transcript: sourceTranscript,
      ),
      RecapSourceType.video || RecapSourceType.image => RecapSource(
        type: type,
        localPath: sourcePath,
        fileName: sourceFileName,
        transcript: sourceTranscript,
      ),
      RecapSourceType.transcript => RecapSource(
        type: type,
        transcript: sourceTranscript,
      ),
    };
  }

  RecapState copyWith({
    RecapSourceType? sourceType,
    bool clearSourceType = false,
    String? sourceUrl,
    bool clearUrl = false,
    String? sourcePath,
    bool clearPath = false,
    String? sourceFileName,
    String? sourceTranscript,
    String? title,
    String? language,
    String? error,
    bool clearError = false,
    RecapScript? script,
    bool? generating,
    double? demoProgress,
    bool? lastDemo,
    String? projectId,
    bool clearScript = false,
  }) => RecapState(
    sourceType: clearSourceType ? null : (sourceType ?? this.sourceType),
    sourceUrl: clearUrl ? null : (sourceUrl ?? this.sourceUrl),
    sourcePath: clearPath ? null : (sourcePath ?? this.sourcePath),
    sourceFileName: sourceFileName ?? this.sourceFileName,
    sourceTranscript: sourceTranscript ?? this.sourceTranscript,
    title: title ?? this.title,
    language: language ?? this.language,
    error: clearError ? null : (error ?? this.error),
    script: clearScript ? null : (script ?? this.script),
    generating: generating ?? this.generating,
    demoProgress: demoProgress ?? this.demoProgress,
    lastDemo: lastDemo ?? this.lastDemo,
    projectId: projectId ?? this.projectId,
  );
}

class RecapController extends StateNotifier<RecapState> {
  RecapController({
    required RecapService recapService,
    required ProjectRepository projects,
    required FileLocations locations,
    required JsonFileStore store,
  }) : _recap = recapService,
       _projects = projects,
       _locations = locations,
       _store = store,
       super(const RecapState());

  final RecapService _recap;
  final ProjectRepository _projects;
  final FileLocations _locations;
  final JsonFileStore _store;

  Timer? _demoTimer;
  String? _lastTitle;
  String? _lastLanguage;
  bool _lastDemoFlag = false;
  bool _cancelled = false;

  void setSourceType(RecapSourceType type) {
    if (type == RecapSourceType.youtube || type == RecapSourceType.tiktok) {
      state = RecapState(
        sourceType: type,
        title: state.title,
        language: state.language,
      );
    } else if (type == RecapSourceType.transcript) {
      state = RecapState(
        sourceType: type,
        title: state.title,
        language: state.language,
      );
    }
  }

  void setSourceUrl(String url) {
    state = state.copyWith(sourceUrl: url.trim(), clearError: true);
  }

  void setTranscript(String text) {
    state = state.copyWith(sourceTranscript: text, clearError: true);
  }

  void setTitle(String title) => state = state.copyWith(title: title);
  void setLanguage(String language) =>
      state = state.copyWith(language: language);

  /// Replaces the current script (used by inline narration edits on the
  /// Auto Recap live script stage).
  void replaceScript(RecapScript script) =>
      state = state.copyWith(script: script);

  /// Picks a local video/image file and imports it into the media area.
  Future<bool> pickLocalFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'mp4',
        'mov',
        'mkv',
        'webm',
        'avi',
        'm4v',
        '3gp',
        'jpg',
        'jpeg',
        'png',
        'webp',
      ],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return false;
    final picked = result.files.single;
    final originalPath = picked.path;
    if (originalPath == null) {
      state = state.copyWith(
        error: 'That file cannot be accessed. Try a different file.',
        clearSourceType: true,
      );
      return false;
    }
    try {
      final validated = RecapSourceValidator.fromLocalPath(originalPath);
      final mediaDir = await _locations.media();
      final fileName = FileLocations.uniqueName(
        validated.fileName?.split('.').first ?? 'upload',
        originalPath.split('.').last,
      );
      final dest = File('${mediaDir.path}/$fileName');
      await File(originalPath).copy(dest.path);
      state = state.copyWith(
        sourceType: validated.type,
        sourcePath: dest.path,
        sourceFileName: validated.fileName,
        clearError: true,
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }

  Future<void> generate({
    required String title,
    required String language,
    bool demo = false,
  }) async {
    final source = state.source;
    if (source == null) {
      state = state.copyWith(
        error: 'Add a source first: paste a URL, upload a file, or paste a transcript.',
      );
      return;
    }
    _cancelled = false;
    _lastTitle = title;
    _lastLanguage = language;
    _lastDemoFlag = demo;

    if (source.url != null &&
        !demo &&
        !RecapSourceValidator.isUrlRetrievalAvailable(source)) {
      state = state.copyWith(
        error:
            'URL retrieval is unavailable in this build. Upload the file or '
            'paste the transcript instead, or use the demo generator.',
        title: title,
      );
      return;
    }

    state = state.copyWith(
      title: title,
      language: language,
      generating: true,
      demoProgress: 0,
      clearError: true,
    );

    try {
      late final RecapScript script;
      if (demo) {
        script = _orCancel(
          await _generateDemo(title: title, language: language, source: source),
        );
      } else {
        script = _orCancel(
          await _recap.generate(
            title: title,
            language: language,
            source: source,
          ),
        );
      }
      if (_cancelled) return;

      await _store.write('recap_scripts', script.id, script.toJson());
      var project = await _projects.create(
        title: title,
        source: source.url ?? source.localPath,
        sourceType: source.type.name,
        language: language,
        modelId: script.modelId,
      );
      if (demo) {
        project = project.copyWith(status: 'ready', progress: 1);
        await _projects.save(project);
      }
      state = state.copyWith(
        generating: false,
        demoProgress: 1,
        script: script,
        projectId: project.id,
        lastDemo: demo,
      );
    } on AppException catch (e) {
      _stopDemoTimer();
      state = state.copyWith(generating: false, error: e.message);
    } catch (e) {
      _stopDemoTimer();
      state = state.copyWith(
        generating: false,
        error:
            'Recap generation failed. ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Future<RecapScript> _generateDemo({
    required String title,
    required String language,
    required RecapSource source,
  }) async {
    final script = await _recap.generateDemo(
      title: title,
      language: language,
      source: source,
    );
    // Simulate staged progress so cancel/retry are exercised honestly.
    var progress = 0.0;
    for (final target in [0.25, 0.5, 0.75, 1.0]) {
      if (_cancelled) break;
      progress = target;
      state = state.copyWith(demoProgress: progress);
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }
    return script;
  }

  RecapScript _orCancel(RecapScript script) {
    if (_cancelled) throw _CancelledException();
    return script;
  }

  void cancel() {
    _cancelled = true;
    _stopDemoTimer();
    state = state.copyWith(generating: false, demoProgress: state.demoProgress);
  }

  Future<void> retry() async {
    if (_lastTitle == null) return;
    await generate(
      title: _lastTitle!,
      language: _lastLanguage!,
      demo: _lastDemoFlag,
    );
  }

  /// Clears a picked file so the user can choose another.
  void copyWithSourceReset() {
    state = state.copyWith(
      sourcePath: null,
      sourceFileName: null,
      clearError: true,
    );
  }

  /// Returns the flow to a clean "choose a source" state.
  void replaceWithIdle() {
    _stopDemoTimer();
    _cancelled = true;
    state = const RecapState();
  }

  void _stopDemoTimer() => _demoTimer?.cancel();

  @override
  void dispose() {
    _stopDemoTimer();
    super.dispose();
  }
}

class _CancelledException implements Exception {
  @override
  String toString() => 'Generation cancelled.';
}
