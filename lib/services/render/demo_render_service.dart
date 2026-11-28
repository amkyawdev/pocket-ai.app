import 'dart:async';
import 'dart:math' as math;

import '../../core/storage/file_locations.dart';
import '../../shared/models/render.dart';
import 'render_service.dart';

/// DEMO renderer.
///
/// This is **not** a real encoder. It simulates an FFmpeg pipeline to exercise
/// the UI (progress, cancel, retry) and writes an honest `demo-manifest` file —
/// it never produces a pretend video. Swap in a real implementation of
/// [RenderService] (see `docs/render.md`) to perform actual encoding.
class DemoRenderService implements RenderService {
  DemoRenderService({this.duration = const Duration(seconds: 4)});

  final Duration duration;

  @override
  RenderController start({
    required String projectId,
    required String title,
    required RenderPreset preset,
    required FileLocations locations,
    String? inputVideoPath,
    int durationMs = 0,
    List<String> effects = const [],
  }) {
    final controller = StreamController<RenderEvent>();
    Timer? timer;
    var cancelled = false;
    final random = math.Random(projectId.hashCode);

    final steps = ['scale', 'subtitles', 'audio mix', 'encode'];
    var step = 0;

    void emit() {
      if (cancelled) {
        controller.add(
          const RenderEvent(
            progress: 0,
            status: RenderStatus.cancelled,
            log: 'Render cancelled.',
          ),
        );
        controller.close();
        return;
      }
      final done = step >= steps.length;
      controller.add(
        RenderEvent(
          progress: done
              ? 1.0
              : (step / steps.length) + random.nextDouble() * 0.2,
          status: done ? RenderStatus.done : RenderStatus.running,
          log: done
              ? 'Demo render finished. No real video was encoded.'
              : '[(demo)] ${steps[step]}…',
        ),
      );
      if (done) {
        // Schedule async manifest write; the UI reads outputPath when done.
        RenderArtifact.writeManifest(locations, projectId, title, preset)
            .then((file) {
              controller.add(
                RenderEvent(
                  progress: 1,
                  status: RenderStatus.done,
                  log: 'Demo manifest: ${file.path}',
                  outputPath: file.path,
                ),
              );
              controller.close();
            })
            .catchError((Object e) {
              controller.add(
                RenderEvent(
                  progress: 0,
                  status: RenderStatus.error,
                  error: 'Could not write demo manifest: $e',
                ),
              );
              controller.close();
            });
        return;
      }
      step++;
      timer = Timer(const Duration(milliseconds: 700), emit);
    }

    emit();

    return RenderController(
      controller.stream,
      onCancel: () async {
        cancelled = true;
        timer?.cancel();
      },
    );
  }
}
