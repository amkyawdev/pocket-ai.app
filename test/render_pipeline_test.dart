import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/render-engine/ffmpeg_command_builder.dart';
import 'package:pocket_studio/domain/export/render.dart';

void main() {
  test('default render maps optional audio (silent-safe)', () {
    final args = FfmpegCommandBuilder.build(
      preset: const RenderPreset(),
      inputVideos: ['in.mp4'],
      outputPath: 'out.mp4',
    );
    expect(args.contains('0:a?'), isTrue);
    expect(args.contains('[aout]'), isFalse);
    expect(args.contains('libx264'), isTrue);
    expect(args.last, 'out.mp4');
  });

  test('speed retimes audio via atempo and maps [aout]', () {
    final args = FfmpegCommandBuilder.build(
      preset: const RenderPreset(speed: 1.5),
      inputVideos: ['in.mp4'],
      outputPath: 'out.mp4',
    );
    final fc = args[args.indexOf('-filter_complex') + 1];
    expect(fc.contains('atempo=1.50'), isTrue);
    expect(args.contains('[aout]'), isTrue);
  });

  test('subtitle + trim + effects form a valid chain', () {
    final args = FfmpegCommandBuilder.build(
      preset: const RenderPreset(ratio: Ratios.portrait, quality: '1080p'),
      inputVideos: ['in.mp4'],
      outputPath: 'out.mp4',
      subtitlePath: '/s/a.srt',
      effects: const ['vignette', 'grain'],
      trimStartMs: 1000,
      trimEndMs: 4000,
    );
    expect(args.contains('-ss'), isTrue);
    expect(args.contains('-to'), isTrue);
    final fc = args[args.indexOf('-filter_complex') + 1];
    expect(fc.contains('ass='), isTrue);
    expect(fc.contains('vignette'), isTrue);
    expect(fc.contains('scale=1080:1920'), isTrue);
  });

  test('unsupported effect throws', () {
    expect(
      () => FfmpegCommandBuilder.build(
        preset: const RenderPreset(),
        inputVideos: ['in.mp4'],
        outputPath: 'out.mp4',
        effects: const ['nope'],
      ),
      throwsArgumentError,
    );
  });
}
