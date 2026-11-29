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
      if (cancelled) return;
      if (preset.speed < 0.5 || preset.speed > 2.0) {
        throw ArgumentError('Playback speed must be between 0.5x and 2.0x.');
      }
      if (trimStartMs < 0 ||
          (trimEndMs != 0 && trimEndMs <= trimStartMs) ||
          (trimStartMs > 0 && trimEndMs == 0)) {
        throw ArgumentError('Invalid trim range. Select a valid start and end.');
      }
      final size = preset.dimensions;
      final unsupported = effects.where(
        (effect) => _effectFilter(effect, size.width, size.height, preset.fps) == null,
      ).toList();
      if (unsupported.isNotEmpty) {
        throw ArgumentError('Unsupported export effects: ${unsupported.join(', ')}. Remove them before rendering.');
      }
      final outDir = await locations.renderOutput();
      if (cancelled) return;
      final outPath =
          '${outDir.path}/pocket_studio_${projectId}_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final cmd = _buildCommand(
        preset: preset,
        input: inputVideoPath,
        output: outPath,
        effects: effects,
        trimStartMs: trimStartMs,
        trimEndMs: trimEndMs,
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
          if (ReturnCode.isSuccess(rc) &&
              await File(outPath).exists() &&
              await File(outPath).length() > 0) {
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
            final output = ReturnCode.isSuccess(rc)
                ? 'FFmpeg reported success, but no non-empty output file was found.'
                : await session.getOutput() ?? 'return code $rc';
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
          final sourceDuration = trimEndMs > trimStartMs
              ? trimEndMs - trimStartMs
              : durationMs;
          final expectedMs = sourceDuration / preset.speed;
          if (expectedMs > 0) {
            final p = (t / expectedMs).clamp(0.0, 0.98);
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
      // A cancel request may arrive while FFmpegKit is creating the session.
      if (cancelled) await session?.cancel();
    }

    run().catchError((Object error) async {
      if (!cancelled && !controller.isClosed) {
        _emit(controller, RenderEvent(
          progress: 0,
          status: RenderStatus.error,
          error: 'Could not start FFmpeg export: $error',
        ));
        await controller.close();
      }
    });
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
      final f = _effectFilter(e, d.width, d.height, preset.fps);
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
    final (encodePresetName, crf) = switch (preset.encodePreset) {
      'fast' => ('veryfast', 26),
      'high' => ('slow', 18),
      _ => ('medium', 23),
    };
    return '-y ${trim}-i "$input" -vf "$vf" ${af}-r ${preset.fps} -c:v libx264 '
        '-preset $encodePresetName -crf $crf -pix_fmt yuv420p -c:a aac -b:a 192k '
        '-movflags +faststart "$output"';
  }

  /// Maps effect ids to real FFmpeg filters (zoompan/shake/flash/etc.).
  /// Unsupported effects return null and cause an explicit export error.
  String? _effectFilter(String id, int w, int h, int fps) => switch (id) {
    'zoom_in' => "zoompan=z='min(zoom+0.0015,1.5)':d=1:s=${w}x${h}:fps=$fps",
    'slow_zoom' => "zoompan=z='min(zoom+0.0006,1.3)':d=1:s=${w}x${h}:fps=$fps",
    'zoom_out' =>
      "zoompan=z='if(lte(zoom,1.0),1.5,max(1.001,zoom-0.0015))':d=1:s=${w}x${h}:fps=$fps",
    'pan' =>
      "zoompan=z='1.25':x='(iw-iw/zoom)*on/(25*$fps)':y='ih/2-(ih/zoom/2)':d=1:s=${w}x${h}:fps=$fps",
    'shake' => "crop=iw-16:ih-16:'8+8*sin(t*40)':'8+8*cos(t*33)',scale=$w:$h",
    'flash' => "eq=brightness='if(lt(mod(t,2),0.1),0.7,0)'",
    'motion_blur' => 'tmix=frames=4',
    'grain' => 'noise=alls=12:allf=t',
    'vignette' => 'vignette',
    'color_grade' => 'eq=contrast=1.1:saturation=1.15',
    'light_leak' => 'colorbalance=rs=.12:gs=.05:bs=-.05',
    'glitch' || 'rgb_split' => 'chromashift=cbh=4:crh=-4',
    _ => null,
  };
}
