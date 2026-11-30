import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/feature/history/render_history_repository.dart';
import 'package:pocket_studio/media/render-engine/render_service.dart' as svc;
import 'package:pocket_studio/media/render-engine/ffmpeg_command_builder.dart';
import 'package:pocket_studio/domain/project/project.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/domain/export/render.dart';

enum RenderPhase { idle, running, done, cancelled, error }

class RenderState {
  const RenderState({
    this.preset = const RenderPreset(),
    this.projects = const [],
    this.selectedProject,
    this.phase = RenderPhase.idle,
    this.progress = 0,
    this.log = '',
    this.outputPath,
    this.error,
  });

  final RenderPreset preset;
  final List<Project> projects;
  final Project? selectedProject;
  final RenderPhase phase;
  final double progress;
  final String log;
  final String? outputPath;
  final String? error;

  bool get busy => phase == RenderPhase.running;

  RenderState copyWith({
    RenderPreset? preset,
    List<Project>? projects,
    Project? selectedProject,
    bool clearSelected = false,
    RenderPhase? phase,
    double? progress,
    String? log,
    bool clearLog = false,
    String? outputPath,
    bool clearOutput = false,
    String? error,
    bool clearError = false,
  }) => RenderState(
    preset: preset ?? this.preset,
    projects: projects ?? this.projects,
    selectedProject: clearSelected
        ? null
        : (selectedProject ?? this.selectedProject),
    phase: phase ?? this.phase,
    progress: progress ?? this.progress,
    log: clearLog ? '' : (log ?? this.log),
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
  );
}

class RenderController extends StateNotifier<RenderState> {
  RenderController({
    required svc.RenderService renderService,
    required FileLocations locations,
    RenderHistoryRepository? history,
  }) : _render = renderService,
       _locations = locations,
       _history = history,
       super(const RenderState());

  final svc.RenderService _render;
  final FileLocations _locations;
  final RenderHistoryRepository? _history;
  svc.RenderController? _active;
  MovieRecapProject? _editorProject;

  void setEditorProject(MovieRecapProject project) {
    if (state.busy) return;
    _editorProject = project;
    final now = DateTime.now();
    final item = Project(
      id: project.id,
      title: project.title,
      source: project.sourcePath,
      sourceType: 'video',
      status: project.status,
      createdAt: project.createdAt ?? now,
      updatedAt: project.updatedAt ?? now,
      durationSec: (project.media?.durationMs ?? 0) / 1000,
    );
    state = state.copyWith(
      projects: [item],
      selectedProject: item,
      preset: state.preset.copyWith(speed: project.speed),
      phase: RenderPhase.idle,
      clearOutput: true,
      clearError: true,
      clearLog: true,
    );
  }

  void setProjects(List<Project> projects) {
    if (state.busy) return;
    _editorProject = null;
    if (identical(projects, state.projects)) return;
    Project? selected;
    for (final project in projects) {
      if (project.id == state.selectedProject?.id) {
        selected = project;
        break;
      }
    }
    selected ??= projects.isNotEmpty ? projects.first : null;
    state = state.copyWith(
      projects: projects,
      selectedProject: selected,
      clearSelected: selected == null,
    );
  }

  void selectProject(Project? project) =>
      state = state.copyWith(selectedProject: project);

  void updatePreset(RenderPreset preset) =>
      state = state.copyWith(preset: preset);

  Future<void> start() async {
    final project = state.selectedProject;
    if (project == null) {
      state = state.copyWith(error: 'Select a project to export.');
      return;
    }
    if (state.busy) return;

    state = state.copyWith(
      phase: RenderPhase.running,
      progress: 0,
      clearLog: true,
      clearError: true,
      clearOutput: true,
    );

    // Durable render-history record (also covers the FFmpeg export path).
    final historyJobId = 'ff_${DateTime.now().millisecondsSinceEpoch}';
    await _history?.record(
      RenderHistoryEntry(
        jobId: historyJobId,
        inputRef: _inputRef(project.source),
        config: {
          'engine': 'ffmpeg',
          'preset': state.preset.toJson(),
          'trimStartMs': _editorProject?.trimStartMs ?? 0,
          'trimEndMs': _editorProject?.trimEndMs ?? 0,
        },
        createdAt: DateTime.now(),
      ),
    );

    try {
      final subtitlePath = state.preset.subtitleBurnIn
          ? await _writeBurnInSubtitles()
          : null;
      final controller = _render.start(
        projectId: project.id,
        title: project.title,
        preset: state.preset,
        locations: _locations,
        inputVideoPath: project.source,
        durationMs: ((project.durationSec ?? 0) * 1000).round(),
        effects: _editorProject?.effects ?? const [],
        trimStartMs: _editorProject?.trimStartMs ?? 0,
        trimEndMs: _editorProject?.trimEndMs ?? 0,
        subtitlePath: subtitlePath,
      );
      _active = controller;
      await for (final event in controller.events) {
        if (!mounted) return;
        final nextPhase = _phaseFor(event.status);
        state = state.copyWith(
          progress: event.progress.clamp(0, 1),
          log: (state.log + '\n${event.log ?? ''}').trim(),
          phase: nextPhase,
          outputPath: event.outputPath ?? state.outputPath,
          error: event.error ??
              (event.status == RenderStatus.error ? 'Render failed.' : null),
        );
        if (event.status != RenderStatus.running) {
          await _recordHistoryTerminal(historyJobId, event);
          break;
        }
      }
      if (mounted && state.phase == RenderPhase.running) {
        state = state.copyWith(
          phase: RenderPhase.error,
          error: 'Render ended without a completion event.',
        );
        await _history?.updateStatus(
          jobId: historyJobId,
          status: RenderHistoryEntry.statusError,
          error: 'Render ended without a completion event.',
          finishedAt: DateTime.now(),
        );
      }
    } catch (error) {
      if (mounted) {
        state = state.copyWith(
          phase: RenderPhase.error,
          error: 'Render failed: $error',
        );
      }
      await _history?.updateStatus(
        jobId: historyJobId,
        status: RenderHistoryEntry.statusError,
        error: 'Render failed: $error',
        finishedAt: DateTime.now(),
      );
    } finally {
      _active = null;
    }
  }

  Future<void> _recordHistoryTerminal(
    String jobId,
    svc.RenderEvent event,
  ) async {
    final status = switch (event.status) {
      RenderStatus.done => RenderHistoryEntry.statusDone,
      RenderStatus.cancelled => RenderHistoryEntry.statusCancelled,
      _ => RenderHistoryEntry.statusError,
    };
    await _history?.updateStatus(
      jobId: jobId,
      status: status,
      progress: event.progress.clamp(0, 1),
      outputPath: event.outputPath,
      error: event.error,
      finishedAt: DateTime.now(),
    );
  }

  static String _inputRef(String? source) {
    if (source == null || source.isEmpty) return 'media';
    final parts = source
        .split(RegExp(r'[/\\]'))
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? 'media' : parts.last;
  }

  /// Writes the editor's script subtitles to a temp .srt so the FFmpeg renderer
  /// can burn them into the video.
  Future<String?> _writeBurnInSubtitles() async {
    final project = _editorProject;
    final scenes = project?.script?.scenes;
    if (scenes == null || scenes.isEmpty) return null;
    final buffer = StringBuffer();
    var index = 1;
    for (final scene in scenes) {
      final text = scene.subtitle.isNotEmpty ? scene.subtitle : scene.narration;
      if (text.trim().isEmpty) continue;
      buffer
        ..writeln(index)
        ..writeln(
          '${_srtTime(scene.startMs)} --> ${_srtTime(scene.startMs + scene.durationMs)}',
        )
        ..writeln(text)
        ..writeln();
      index++;
    }
    if (index == 1) return null;
    final dir = await _locations.temp();
    final file = File('${dir.path}/burn_${project!.id}.srt');
    await file.writeAsString(buffer.toString());
    return file.path;
  }

  static String _srtTime(int ms) {
    final h = (ms ~/ 3600000).toString().padLeft(2, '0');
    final m = ((ms ~/ 60000) % 60).toString().padLeft(2, '0');
    final s = ((ms ~/ 1000) % 60).toString().padLeft(2, '0');
    final milli = (ms % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$milli';
  }

  RenderPhase _phaseFor(String status) => switch (status) {
    RenderStatus.done => RenderPhase.done,
    RenderStatus.error => RenderPhase.error,
    RenderStatus.cancelled => RenderPhase.cancelled,
    _ => RenderPhase.running,
  };

  Future<void> cancel() async {
    await _active?.cancel();
    if (!mounted) return;
    state = state.copyWith(
      phase: RenderPhase.cancelled,
      log: (state.log + '\nCancelled by user.').trim(),
    );
  }

  Future<void> retry() async {
    if (state.selectedProject != null) await start();
  }

  /// Preview of the real FFmpeg command that a wired renderer would run.
  String get previewCommand {
    final project = state.selectedProject;
    if (project == null) return '';
    try {
      return FfmpegCommandBuilder.build(
        preset: state.preset,
        inputVideos: [project.source ?? 'input.mp4'],
        outputPath: _locations.publicRenderDirectoryLabel,
        subtitlePath: null,
      ).join(' ');
    } catch (_) {
      return '';
    }
  }
}
