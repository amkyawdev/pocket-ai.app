import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/feature/rendering/render_controller.dart' as ui;
import 'package:pocket_studio/media/render-engine/render_service.dart' as svc;
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/domain/export/render.dart';

class RecordingRenderer implements svc.RenderService {
  int? trimStart;
  int? trimEnd;
  String? source;
  List<String>? effects;
  double? speed;
  bool fail = false;

  @override
  svc.RenderController start({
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
  }) {
    trimStart = trimStartMs;
    trimEnd = trimEndMs;
    source = inputVideoPath;
    this.effects = effects;
    speed = preset.speed;
    if (fail) throw StateError('backend failed');
    return svc.RenderController(Stream<svc.RenderEvent>.fromIterable([
      const svc.RenderEvent(progress: 0.4, status: RenderStatus.running),
      const svc.RenderEvent(progress: 1, status: RenderStatus.done, outputPath: '/test/output.mp4'),
    ]));
  }
}

void main() {
  test('passes editor project and settings to renderer', () async {
    final backend = RecordingRenderer();
    final controller = ui.RenderController(renderService: backend, locations: FileLocations());
    controller.setEditorProject(const MovieRecapProject(
      id: 'movie', title: 'Movie', sourcePath: '/test/input.mp4',
      trimStartMs: 1000, trimEndMs: 4000, speed: 1.5, effects: ['vignette'],
    ));
    await controller.start();
    expect(backend.source, '/test/input.mp4');
    expect(backend.trimStart, 1000);
    expect(backend.trimEnd, 4000);
    expect(backend.speed, 1.5);
    expect(backend.effects, ['vignette']);
    expect(controller.state.phase, ui.RenderPhase.done);
    expect(controller.state.outputPath, '/test/output.mp4');
    controller.dispose();
  });

  test('start failure is an error and clears stale output', () async {
    final backend = RecordingRenderer();
    final controller = ui.RenderController(renderService: backend, locations: FileLocations());
    controller.setEditorProject(const MovieRecapProject(
      id: 'movie', title: 'Movie', sourcePath: '/test/input.mp4',
    ));
    await controller.start();
    backend.fail = true;
    await controller.start();
    expect(controller.state.phase, ui.RenderPhase.error);
    expect(controller.state.outputPath, isNull);
    expect(controller.state.error, contains('backend failed'));
    controller.dispose();
  });
}
