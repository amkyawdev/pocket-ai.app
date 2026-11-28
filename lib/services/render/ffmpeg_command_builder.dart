import '../../shared/models/render.dart';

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
  }) {
    if (inputVideos.isEmpty) {
      throw ArgumentError('Render requires at least one input video.');
    }
    final args = <String>['-hide_banner', '-y'];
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

    // Audio: optionally mix narration/background music.
    final audioMix = <String>['[0:a]'];
    var audioStart = 1;
    for (var i = 0; i < (audioInputs?.length ?? 0); i++) {
      audioMix.add('[${audioStart + i}:a]');
    }
    for (var i = 0; i < (narrationPath?.length ?? 0); i++) {
      audioMix.add('[${audioStart + (audioInputs?.length ?? 0) + i}:a]');
    }

    if (preset.speed != 1.0 && audioMix.length == 1) {
      // Single built-in audio track; just retime it.
      filters.add('[0:a]atempo=${_num(preset.speed)}[aout]');
    } else if (audioMix.length > 1) {
      // amix of the listed audio inputs.
      final mixInputs = audioMix.join();
      filters.add(
        '$mixInputs'
        '${preset.speed != 1.0 ? 'atempo=${_num(preset.speed)},' : ''}'
        'amix=inputs=${audioMix.length}:duration=longest:dropout_transition=2[aout]',
      );
    } else {
      filters.add('[0:a]anull[aout]');
    }

    final filterComplex = filters.join(';');
    if (filterComplex.contains(';') || filterComplex.contains(',')) {
      args.addAll(['-filter_complex', filterComplex]);
    } else {
      // Single chain without filter_complex is unusual here; keep using it.
      args.addAll(['-filter_complex', filterComplex]);
    }

    args.addAll([
      '-map',
      '[vout]',
      if (lastVideo != '[vout]') ...['-map', lastVideo],
      '-map',
      '[aout]',
      '-c:v',
      'libx264',
      '-preset',
      'medium',
      '-crf',
      preset.quality == '4K' ? '20' : '23',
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

    // Remove the stray logo map if no logo was used.
    if (lastVideo == '[vout]') {
      final finalArgs = <String>[];
      var skipNext = false;
      for (final a in args) {
        if (skipNext) {
          skipNext = false;
          continue;
        }
        finalArgs.add(a);
      }
      return finalArgs;
    }
    return args;
  }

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
