import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:ffmpeg_kit_flutter_new/statistics.dart';

import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/domain/export/render.dart';
import 'package:pocket_studio/media/render-engine/ffmpeg_command_builder.dart';
import 'package:pocket_studio/media/render-engine/render_service.dart';

/// Real FFmpeg renderer (ffmpeg_kit_flutter_new) — the single render engine.
///
/// The actual command line is produced by [FfmpegCommandBuilder] (unit-tested),
/// so scale/pad, visual effects, subtitle burn-in, speed, audio mixing
/// (voiceover / BGM), logo overlay and trim all flow through one code path.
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
    String? subtitlePath,
    List<String> audioInputs = const [],
    List<String> narrationPaths = const [],
    String? logoPath,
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

      final outDir = await locations.renderOutput();
      if (cancelled) return;
      final outPath =
          '${outDir.path}/pocket_studio_${projectId}_${DateTime.now().millisecondsSinceEpoch}.mp4';

      final List<String> args;
      try {
        args = FfmpegCommandBuilder.build(
          preset: preset,
          inputVideos: [inputVideoPath],
          outputPath: outPath,
          subtitlePath: subtitlePath,
          logoPath: logoPath,
          audioInputs: audioInputs.isEmpty ? null : audioInputs,
          narrationPath: narrationPaths.isEmpty ? null : narrationPaths,
          effects: effects,
          trimStartMs: trimStartMs,
          trimEndMs: trimEndMs,
        );
      } catch (error) {
        _emit(
          controller,
          RenderEvent(
            progress: 0,
            status: RenderStatus.error,
            error: 'Cannot build export: $error',
          ),
        );
        await controller.close();
        return;
      }

      _emit(
        controller,
        RenderEvent(
          progress: 0.02,
          status: RenderStatus.running,
          log: 'ffmpeg ${args.join(' ')}',
        ),
      );

      session = await FFmpegKit.executeWithArgumentsAsync(
        args,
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
      if (cancelled) await session?.cancel();
    }

    run().catchError((Object error) async {
      if (!cancelled && !controller.isClosed) {
        _emit(
          controller,
          RenderEvent(
            progress: 0,
            status: RenderStatus.error,
            error: 'Could not start FFmpeg export: $error',
          ),
        );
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
}