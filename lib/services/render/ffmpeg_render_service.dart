import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:ffmpeg_kit_flutter_new/statistics.dart';

import '../../core/storage/file_locations.dart';
import '../../shared/models/render.dart';
import 'render_service.dart';

/// Real FFmpeg renderer (ffmpeg_kit_flutter_new). Encodes the project video to
/// the chosen ratio/resolution/fps, applies supported motion/visual effects as
/// FFmpeg filters, and writes an MP4 to the output directory.
class FfmpegRenderService implements RenderService {
  @override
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
  }) {
    final controller = StreamController<RenderEvent>();
    FFmpegSession? session;
    var cancelled = false;

    Future<void> run() async {
      if (inputVideoPath == null || !await File(inputVideoPath).exists()) {
        _emit(
          controller,
          const RenderEvent(
            progress: 0,
            status: RenderStatus.error,
            error: 'No input video to render. Import a video first.',
          ),
        );
        await controller.close();
        return;
      }
      final outDir = await locations.renderOutput();
      final outPath =
          '${outDir.path}/pocket_studio_${projectId}_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final cmd = _buildCommand(
        preset: preset,
        input: inputVideoPath,
        output: outPath,
        effects: effects,
      );
      _emit(
        controller,
        RenderEvent(
          progress: 0.02,
          status: RenderStatus.running,
          log: 'ffmpeg $cmd',
        ),
      );

      session = await FFmpegKit.executeAsync(
        cmd,
        (session) async {
          final rc = await session.getReturnCode();
          if (cancelled) return;
          if (ReturnCode.isSuccess(rc)) {
            _emit(
              controller,
              RenderEvent(
                progress: 1,
                status: RenderStatus.done,
                outputPath: outPath,
                log: 'Export complete: $outPath',
              ),
            );
          } else {
            final output = await session.getOutput() ?? 'return code $rc';
            _emit(
              controller,
              RenderEvent(
                progress: 0,
                status: RenderStatus.error,
                error: 'FFmpeg failed: ${_short(output)}',
                log: output,
              ),
            );
          }
          await controller.close();
        },
        (log) {},
        (Statistics stats) {
          if (cancelled) return;
          final t = stats.getTime();
          if (durationMs > 0) {
            final p = (t / durationMs).clamp(0.0, 0.98);
            _emit(
              controller,
              RenderEvent(
                progress: p,
                status: RenderStatus.running,
                log: '${(p * 100).round()}%',
              ),
            );
          }
        },
      );
    }

    run();
    return RenderController(
      controller.stream,
      onCancel: () async {
        cancelled = true;
        await session?.cancel();
        if (!controller.isClosed) {
          _emit(
            controller,
            const RenderEvent(
              progress: 0,
              status: RenderStatus.cancelled,
              log: 'Cancelled',
            ),
          );
          await controller.close();
        }
      },
    );
  }

  void _emit(StreamController<RenderEvent> c, RenderEvent e) {
    if (!c.isClosed) c.add(e);
  }

  static String _short(String s) =>
      s.length > 400 ? s.substring(s.length - 400) : s;

  String _buildCommand({
    required RenderPreset preset,
    required String input,
    required String output,
    required List<String> effects,
    int trimStartMs = 0,
    int trimEndMs = 0,
  }) {
    final d = preset.dimensions;
    final filters = <String>[
      'scale=${d.width}:${d.height}:force_original_aspect_ratio=decrease',
      'pad=${d.width}:${d.height}:(ow-iw)/2:(oh-ih)/2:color=black',
    ];
    for (final e in effects) {
      final f = _effectFilter(e);
      if (f != null) filters.add(f);
    }
    if (preset.speed != 1.0) {
      filters.add('setpts=PTS/${preset.speed.toStringAsFixed(2)}');
    }
    final vf = filters.join(',');
    final af = preset.speed != 1.0
        ? '-af atempo=${preset.speed.toStringAsFixed(2)} '
        : '';
    final trim = (trimEndMs > trimStartMs && trimStartMs >= 0)
        ? '-ss ${(trimStartMs / 1000).toStringAsFixed(3)} '
              '-to ${(trimEndMs / 1000).toStringAsFixed(3)} '
        : '';
    return '-y ${trim}-i "$input" -vf "$vf" ${af}-r ${preset.fps} -c:v libx264 '
        '-preset medium -crf 23 -pix_fmt yuv420p -c:a aac -b:a 192k '
        '-movflags +faststart "$output"';
  }

  /// Maps a motion/visual effect id to a real FFmpeg filter (null = the effect
  /// is not expressible in this build and is skipped, honestly).
  String? _effectFilter(String id) => switch (id) {
    'vignette' => 'vignette',
    'grain' => 'noise=alls=12:allf=t',
    'color_grade' => 'eq=contrast=1.1:saturation=1.15',
    'light_leak' => 'colorbalance=rs=.12:gs=.05:bs=-.05',
    'motion_blur' => 'tmix=frames=3',
    'glitch' || 'rgb_split' => 'chromashift=cbh=4:crh=-4',
    _ => null,
  };
}
