import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/domain/project/movie_recap_repository.dart';
import 'package:pocket_studio/feature/subtitles/subtitle_repository.dart';
import 'package:pocket_studio/domain/project/job_service.dart';
import 'package:pocket_studio/media/playback/media_probe.dart';
import 'package:pocket_studio/domain/project/scene_baseline.dart';
import 'package:pocket_studio/domain/usecases/recap_service.dart';
import 'package:pocket_studio/domain/usecases/source_validator.dart';
import 'package:pocket_studio/media/render-engine/render_service.dart' as render;
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/core/model/recap_script.dart';
import 'package:pocket_studio/domain/export/render.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

class MovieRecapUiState {
  const MovieRecapUiState({
    this.projects = const [],
    this.loading = true,
    this.error,
    this.info,
    this.current,
    this.job,
  });

  final List<MovieRecapProject> projects;
  final bool loading;
  final String? error;
  final String? info;
  final MovieRecapProject? current;
  final JobState? job;

  MovieRecapUiState copyWith({
    List<MovieRecapProject>? projects,
    bool? loading,
    String? error,
    bool clearError = false,
    String? info,
    bool clearInfo = false,
    MovieRecapProject? current,
    bool clearCurrent = false,
    JobState? job,
  }) => MovieRecapUiState(
    projects: projects ?? this.projects,
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
    info: clearInfo ? null : (info ?? this.info),
    current: clearCurrent ? null : (current ?? this.current),
    job: job ?? this.job,
  );
}

class MovieRecapController extends StateNotifier<MovieRecapUiState> {
  MovieRecapController({
    required MovieRecapRepository repository,
    required RecapService recapService,
    required SubtitleRepository subtitleRepository,
    required render.RenderService renderService,
    required FileLocations locations,
  }) : _repo = repository,
       _recap = recapService,
       _subs = subtitleRepository,
       _renderService = renderService,
       _locations = locations,
       super(const MovieRecapUiState()) {
    load();
  }

  final MovieRecapRepository _repo;
  final RecapService _recap;
  final SubtitleRepository _subs;
  final render.RenderService _renderService;
  final FileLocations _locations;

  JobEngine? _engine;

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final projects = await _repo.list();
      state = state.copyWith(projects: projects, loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: 'Could not load projects.');
    }
  }

  Future<void> selectProject(String id) async {
    final project = await _repo.get(id);
    state = state.copyWith(current: project);
  }

  Future<bool> importVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'mp4',
        'mov',
        'm4v',
        '3gp',
        'mkv',
        'webm',
        'avi',
        'srt',
        'txt',
      ],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return false;
    final path = result.files.single.path;
    if (path == null) return false;

    final lower = path.toLowerCase();
    final isSubtitle = lower.endsWith('.srt') || lower.endsWith('.txt');
    if (isSubtitle) {
      return _importTranscript(path);
    }
    return importSource(path);
  }

  /// Copies media into `media/`, probes it and creates a project.
  Future<bool> importSource(String path) async {
    try {
      if (!await File(path).exists()) {
        state = state.copyWith(error: 'File not found: $path');
        return false;
      }
      final name = path.split(RegExp(r'[/\\]')).last;
      final mediaDir = await _locations.media();
      final destPath =
          '${mediaDir.path}/${FileLocations.uniqueName(name.split('.').first, name.split('.').last)}';
      await File(path).copy(destPath);

      final media = await MediaProbe.probeFile(destPath);
      final project = await _repo.create(
        title: name.split('.').first,
        sourcePath: destPath,
        sourceName: name,
        media: media,
      );
      state = state.copyWith(
        projects: [project, ...state.projects],
        current: project,
        clearError: true,
        info: 'Imported ${name}. Metadata: ${_mediaSummary(media)}',
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        error: 'Import failed. ${e.toString().replaceFirst('Exception: ', '')}',
      );
      return false;
    }
  }

  Future<bool> _importTranscript(String path) async {
    try {
      final doc = await _subs.importFromFile(path);
      final text = doc.cues.map((c) => c.text).join('\n');
      final project = await _repo.create(title: doc.title, transcript: text);
      state = state.copyWith(
        projects: [project, ...state.projects],
        current: project,
        info: 'Imported transcript with ${doc.cues.length} subtitles.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Could not import transcript file.');
      return false;
    }
  }

  String _mediaSummary(VideoMediaInfo m) {
    if (!m.probedOk) {
      return m.probeNote ?? 'metadata unavailable';
    }
    final seconds = (m.durationMs / 1000).round();
    final codec = m.codec == null ? '' : ', ${m.codec}';
    return '${m.width}×${m.height}, ${seconds}s$codec';
  }

  Future<void> saveProject(MovieRecapProject project) async {
    final saved = await _repo.update(project);
    state = state.copyWith(
      current: saved,
      projects: state.projects
          .map((p) => p.id == saved.id ? saved : p)
          .toList(),
      clearError: true,
    );
  }

  Future<void> deleteProject(String id) async {
    await _repo.delete(id);
    await load();
    if (state.current?.id == id) {
      state = state.copyWith(clearCurrent: true);
    }
  }

  void setInfo(String message) => state = state.copyWith(info: message);
  void clearInfo() => state = state.copyWith(clearInfo: true);

  // ---- interactive helpers for the module screens -------------------------

  Future<void> updateTranscript(String text) async {
    final project = state.current;
    if (project == null) return;
    await saveProject(project.copyWith(transcript: text.trim()));
  }

  Future<void> updateAnalysis(MovieAnalysis analysis) async {
    final project = state.current;
    if (project == null) return;
    await saveProject(project.copyWith(analysis: analysis, status: 'analyzed'));
  }

  Future<RecapScript> regenerateScript({required bool demo}) async {
    final project = state.current;
    if (project == null) {
      throw NotAuthenticatedException();
    }
    final script = await _generateScript(project, demo: demo);
    await saveProject(project.copyWith(script: script, status: 'scripted'));
    return script;
  }

  Future<String?> exportSubtitles() async {
    final project = state.current;
    final script = project?.script;
    if (project == null || script == null) {
      _message('No recap script yet. Run the script step first.');
      return null;
    }
    final cues = [
      for (var i = 0; i < script.scenes.length; i++)
        SubtitleCue(
          index: i + 1,
          startMs: script.scenes[i].startMs,
          endMs: script.scenes[i].startMs + script.scenes[i].durationMs,
          text: script.scenes[i].subtitle.isNotEmpty
              ? script.scenes[i].subtitle
              : script.scenes[i].narration,
        ),
    ];
    final doc = SubtitleDocument(
      cues: cues,
      title: project.title,
      language: project.subtitleLanguage,
    );
    if (cues.isEmpty) {
      _message('Nothing to export yet.');
      return null;
    }
    final file = await _subs.saveSrt(doc, fileName: '${project.title}_movie');
    state = state.copyWith(info: 'Subtitles exported to ${file.path}');
    return file.path;
  }

  void _message(String text) => state = state.copyWith(info: text);

  Future<void> toggleEffect(String effectId) async {
    final project = state.current;
    if (project == null) return;
    final effects = [...project.effects];
    if (effects.contains(effectId)) {
      effects.remove(effectId);
    } else {
      effects.add(effectId);
    }
    await saveProject(project.copyWith(effects: effects));
  }

  // ---- automatic engine pipeline -----------------------------------------

  Future<void> runPipeline({bool demo = false}) async {
    final project = state.current;
    if (project == null) {
      state = state.copyWith(error: 'Open a movie recap project first.');
      return;
    }
    _engine = JobEngine(
      id: 'auto_${project.id}',
      name: 'Automatic movie recap',
    );
    state = state.copyWith(job: _engine!.state);
    _engine!.stream.listen((job) {
      state = state.copyWith(job: job);
      if (job.finished) {
        state = state.copyWith(
          info: _finishMessage(job.status),
          clearError: true,
        );
      }
    });
    await _engine!.start((p) => _pipelineWork(project, p, demo: demo));
  }

  String _finishMessage(JobStatus status) => switch (status) {
    JobStatus.done => 'Automatic recap pipeline finished.',
    JobStatus.cancelled => 'Automatic recap pipeline cancelled.',
    JobStatus.error => 'Automatic recap pipeline failed.',
    _ => '',
  };

  Future<void> cancelPipeline() => _engine?.cancel() ?? Future.value();
  Future<void> retryPipeline() => _engine?.retry() ?? Future.value();

  Future<void> _pipelineWork(
    MovieRecapProject base,
    JobProgress p, {
    required bool demo,
  }) async {
    var project = base;
    p.update('Probing media', 0.05);

    if (project.media == null && project.sourcePath != null) {
      p.checkCancelled();
      final media = await MediaProbe.probeFile(project.sourcePath!);
      project = project.copyWith(media: media);
      await _repo.update(project);
    }

    p.update('Detecting scenes', 0.3);
    p.checkCancelled();
    final analysis = project.media != null
        ? SceneBaseline.segment(project.media!.durationMs)
        : MovieAnalysis(
            sourceDurationMs: 0,
            segments: const [],
            method: 'unavailable',
            notes: const [
              'No media metadata — scene detection is unavailable for this '
                  'source. Add a video to enable the baseline.',
            ],
          );
    project = project.copyWith(analysis: analysis, status: 'analyzed');
    await _repo.update(project);

    p.update('Writing recap script', 0.55);
    p.checkCancelled();
    final script = await _generateScript(project, demo: demo);
    project = project.copyWith(script: script, status: 'scripted');
    await _repo.update(project);

    p.update('Building subtitles', 0.75);
    p.checkCancelled();
    await _buildSubtitles(project, script);

    p.update('Applying effects', 0.85);
    p.checkCancelled();
    if (project.effects.isEmpty) {
      project = project.copyWith(effects: const ['zoom_in', 'color_grade']);
      await _repo.update(project);
    }

    p.update('Rendering export', 0.9);
    p.checkCancelled();
    await _export(project, p);
  }

  Future<RecapScript> _generateScript(
    MovieRecapProject project, {
    required bool demo,
  }) async {
    if (!demo && project.transcript != null) {
      try {
        return await _recap.generate(
          title: project.title,
          language: project.subtitleLanguage,
          source: RecapSource(
            type: RecapSourceType.transcript,
            transcript: project.transcript,
          ),
        );
      } on AppException {
        // Fall through to demo and let the notes say why.
      }
    }
    final source = RecapSource(
      type: project.transcript != null
          ? RecapSourceType.transcript
          : RecapSourceType.video,
      transcript: project.transcript,
      localPath: project.sourcePath,
    );
    return _recap.generateDemo(
      title: project.title,
      language: project.subtitleLanguage,
      source: source,
    );
  }

  Future<void> _buildSubtitles(
    MovieRecapProject project,
    RecapScript script,
  ) async {
    final cues = [
      for (var i = 0; i < script.scenes.length; i++)
        SubtitleCue(
          index: i + 1,
          startMs: script.scenes[i].startMs,
          endMs: script.scenes[i].startMs + script.scenes[i].durationMs,
          text: script.scenes[i].subtitle.isNotEmpty
              ? script.scenes[i].subtitle
              : script.scenes[i].narration,
        ),
    ];
    final doc = SubtitleDocument(
      cues: cues,
      title: project.title,
      language: project.subtitleLanguage,
    );
    if (cues.isNotEmpty) {
      await _subs.saveSrt(doc, fileName: '${project.title}_auto');
    }
  }

  Future<void> _export(MovieRecapProject project, JobProgress p) async {
    // A transcript alone is not a video export.
    if (project.sourcePath == null) {
      throw Exception('No video source. Import a video before exporting.');
    }
    p.update('Rendering export', 0.9);
    final controller = _renderService.start(
      projectId: project.id,
      title: project.title,
      preset: RenderPreset(speed: project.speed),
      locations: _locations,
      inputVideoPath: project.sourcePath,
      durationMs: project.media?.durationMs ?? 0,
      effects: project.effects,
      trimStartMs: project.trimStartMs,
      trimEndMs: project.trimEndMs,
    );
    String? outputPath;
    String? error;
    await for (final e in controller.events) {
      if (e.status == RenderStatus.running) {
        p.update('Rendering export', (0.9 + e.progress * 0.1).clamp(0.9, 1.0));
      }
      if (e.outputPath != null) outputPath = e.outputPath;
      if (e.error != null) error = e.error;
    }
    if (error != null) throw Exception(error);
    if (outputPath == null || outputPath.isEmpty) {
      throw Exception('Export finished without a video output path.');
    }
    final saved = await _repo.update(
      project.copyWith(status: 'exported', outputPath: outputPath),
    );
    state = state.copyWith(
      current: saved,
      info: 'Exported: $outputPath',
    );
  }
}
