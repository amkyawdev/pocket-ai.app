import 'dart:async';
import 'dart:io';

import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/domain/export/render.dart';

/// Progress event emitted by a [RenderService].
class RenderEvent {
  const RenderEvent({
    required this.progress,
    required this.status,
    this.log,
    this.outputPath,
    this.error,
  });

  final double progress; // 0..1
  final String status; // RenderStatus.*
  final String? log;
  final String? outputPath;
  final String? error;

  static const done = RenderEvent(progress: 1, status: RenderStatus.done);
}

/// Abstraction for export backends. The configured implementation may vary;
/// callers must use its emitted status and errors rather than assume success.
abstract class RenderService {
  /// Starts rendering [projectId] with [preset]. Emits progress events until
  /// the stream completes. Returns a controller so the caller can cancel.
  RenderController start({
    required String projectId,
    required String title,
    required RenderPreset preset,
    required FileLocations locations,
    String? inputVideoPath,
    int durationMs = 0,
    List<String> effects = const [],
    int trimStartMs = 0,
    int trimEndMs = 0,
    String? subtitlePath,
    List<String> audioInputs = const [],
    List<String> narrationPaths = const [],
    String? logoPath,
  });
}

/// Handle returned by [RenderService.start] to observe and cancel a job.
class RenderController {
  RenderController(this.events, {this.onCancel});

  final Stream<RenderEvent> events;
  final Future<void> Function()? onCancel;

  Future<void> cancel() async => onCancel?.call();
}

/// Decodes a render-manifest written by the demo renderer (used only to show
/// the dashboard's "output" state honestly).
class RenderArtifact {
  RenderArtifact._();

  static const int version = 1;

  static Future<File> writeManifest(
    FileLocations locations,
    String projectId,
    String title,
    RenderPreset preset,
  ) async {
    final dir = await locations.renderOutput();
    final file = File(
      '${dir.path}/pocket_studio_demo_${projectId}_manifest.json',
    );
    await file.writeAsString(
      '{\n'
      '  "artifact": "demo-manifest",\n'
      '  "version": $version,\n'
      '  "note": "DEMO OUTPUT — no real video was produced yet. Wire a real '
      'FFmpeg binary via RenderService to export actual video.",\n'
      '  "projectId": "$projectId",\n'
      '  "title": "${_jsonEscape(title)}",\n'
      '  "preset": ${_jsonEscape(preset.toJson().toString())}\n'
      '}\n',
      flush: true,
    );
    return file;
  }

  static String _jsonEscape(String s) =>
      s.replaceAll('\\', r'\\').replaceAll('"', r'\"');
}
