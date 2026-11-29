import 'package:pocket_studio/domain/export/render.dart';

/// Builds a real FFmpeg command line for a render preset.
///
/// The builder is pure Dart and unit-tested. It only maps to options that are
/// standard across maintained FFmpeg builds (libx264, aac, `ass`/`subtitles`
/// burn-in, `setpts`/`atempo`, `drawtext`, `amix`). Anything that needs a
/// non-default binary (e.g. a particular codec license) is surfaced as a
/// documented limitation, never silently claimed.
class FfmpegCommandBuilder {
  FfmpegCommandBuilder._();

  /// Builds the argument array. `ffmpeg` binary is prepended by the caller's
  /// platform wrapper.
  ///
  /// [inputVideos] can carry more than one video (e.g. composited scenes);
  /// the first entry is the main video input.
  static List<String> build({
    required RenderPreset preset,
    required List<String> inputVideos,
    required String outputPath,
    String? subtitlePath,
    String? logoPath,
    List<String>? audioInputs,
    List<String>? narrationPath,
    List<String> effects = const [],
    int trimStartMs = 0,
    int trimEndMs = 0,
  }) {
    if (inputVideos.isEmpty) {
      throw ArgumentError('Render requires at least one input video.');
    }
    final args = <String>['-hide_banner', '-y'];
    final hasTrim = trimEndMs > trimStartMs && trimStartMs >= 0;
    if (hasTrim) {
      args.addAll([
        '-ss',
        (trimStartMs / 1000).toStringAsFixed(3),
        '-to',
        (trimEndMs / 1000).toStringAsFixed(3),
      ]);
    }
    for (final video in inputVideos) {
      args.addAll(['-i', video]);
    }
    for (final audio in audioInputs ?? const <String>[]) {
      args.addAll(['-i', audio]);
    }
    for (final n in narrationPath ?? const <String>[]) {
      args.addAll(['-i', n]);
    }

    final dims = preset.dimensions;
    final scale =
        'scale=${dims.width}:${dims.height}:'
        'force_original_aspect_ratio=decrease,pad=${dims.width}:${dims.height}:'
        '(ow-iw)/2:(oh-ih)/2:color=black';

    final filters = <String>[];
    var lastVideo = '[0:v]';

    final vf = StringBuffer('$lastVideo$scale');
    if (effects.isNotEmpty) {
      final fx = <String>[];
      for (final effect in effects) {
        final f = effectFilter(effect, dims.width, dims.height, preset.fps);
        if (f == null) {
          throw ArgumentError('Unsupported export effects: $effect.');
        }
        fx.add(f);
      }
      vf.write(',${fx.join(',')}');
    }
    if (subtitlePath != null) {
      vf.write(',ass=filename=${filterEscape(subtitlePath)}');
    }
    // Apply speed via setpts on the processed video stream.
    if (preset.speed != 1.0) {
      vf.write(',setpts=PTS/${_num(preset.speed)}');
    }
    vf.write('[vout]');
    filters.add(vf.toString());

    lastVideo = '[vout]';

    // Logo overlay (bottom-right) if requested and provided.
    if (logoPath != null && logoPath.isNotEmpty) {
      final logoIndex =
          inputVideos.length +
          (audioInputs?.length ?? 0) +
          (narrationPath?.length ?? 0);
      args.addAll(['-i', logoPath]);
      filters.add(
        '[${logoIndex}:v]scale=w=min(140\\,iw):h=-1[logo];'
        '$lastVideo[logo]overlay=main_w-overlay_w-24:main_h-overlay_h-24[vout2]',
      );
      lastVideo = '[vout2]';
    }

    // Audio: mix narration/BGM or retime when needed. When there is no extra
    // audio and no speed change we keep the source audio with an optional map,
    // so a silent source video still renders (instead of failing on [0:a]).
    final extraAudio =
        (audioInputs?.isNotEmpty ?? false) ||
        (narrationPath?.isNotEmpty ?? false);
    final needsAudioFilter = extraAudio || preset.speed != 1.0;
    if (needsAudioFilter) {
      final audioMix = <String>['[0:a]'];
      var audioStart = 1;
      for (var i = 0; i < (audioInputs?.length ?? 0); i++) {
        audioMix.add('[${audioStart + i}:a]');
      }
      for (var i = 0; i < (narrationPath?.length ?? 0); i++) {
        audioMix.add('[${audioStart + (audioInputs?.length ?? 0) + i}:a]');
      }

      if (preset.speed != 1.0 && audioMix.length == 1) {
        filters.add('[0:a]atempo=${_num(preset.speed)}[aout]');
      } else if (audioMix.length > 1) {
        final mixInputs = audioMix.join();
        filters.add(
          '$mixInputs'
          '${preset.speed != 1.0 ? 'atempo=${_num(preset.speed)},' : ''}'
          'amix=inputs=${audioMix.length}:duration=longest:dropout_transition=2[aout]',
        );
      } else {
        filters.add('[0:a]anull[aout]');
      }
    }

    final filterComplex = filters.join(';');
    if (filterComplex.contains(';') || filterComplex.contains(',')) {
      args.addAll(['-filter_complex', filterComplex]);
    } else {
      // Single chain without filter_complex is unusual here; keep using it.
      args.addAll(['-filter_complex', filterComplex]);
    }

    final (encodeProfile, crf) = switch (preset.encodePreset) {
      'fast' => ('veryfast', preset.quality == '4K' ? '23' : '26'),
      'high' => ('slow', preset.quality == '4K' ? '18' : '20'),
      _ => ('medium', preset.quality == '4K' ? '20' : '23'),
    };
    args.addAll([
      '-map',
      lastVideo,
      if (needsAudioFilter) ...['-map', '[aout]'] else ...['-map', '0:a?'],
      '-c:v',
      'libx264',
      '-preset',
      encodeProfile,
      '-crf',
      crf,
      '-r',
      '${preset.fps}',
      '-pix_fmt',
      'yuv420p',
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-movflags',
      '+faststart',
      '-metadata',
      'title=Pocket Studio recap',
      outputPath,
    ]);
    return args;
  }

  /// Maps effect ids to real FFmpeg filters. Unsupported effects return null.
  static String? effectFilter(String id, int w, int h, int fps) => switch (id) {
    'zoom_in' => "zoompan=z='min(zoom+0.0015,1.5)':d=1:s=${w}x$h:fps=$fps",
    'slow_zoom' => "zoompan=z='min(zoom+0.0006,1.3)':d=1:s=${w}x$h:fps=$fps",
    'zoom_out' =>
      "zoompan=z='if(lte(zoom,1.0),1.5,max(1.001,zoom-0.0015))':d=1:s=${w}x$h:fps=$fps",
    'pan' =>
      "zoompan=z='1.25':x='(iw-iw/zoom)*on/(25*$fps)':y='ih/2-(ih/zoom/2)':d=1:s=${w}x$h:fps=$fps",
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

  static String _num(double v) => v.toStringAsFixed(2);

  /// Escapes a path for use inside an `ass=` filter value (colon/quote/backslash).
  static String filterEscape(String path) {
    if (!path.contains(':') && !path.contains("'") && !path.contains('\\')) {
      return path;
    }
    return path
        .replaceAll('\\', r'\\')
        .replaceAll(':', r'\:')
        .replaceAll("'", r"\'");
  }
}
