import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_studio/media/render-engine/ffmpeg_command_builder.dart';
import 'package:pocket_studio/domain/export/render.dart';

void main() {
  group('FfmpegCommandBuilder', () {
    test('builds a complete argument list for portrait 1080p', () {
      final args = FfmpegCommandBuilder.build(
        preset: const RenderPreset(
          ratio: Ratios.portrait,
          quality: '1080p',
          fps: 30,
        ),
        inputVideos: ['/tmp/in.mp4'],
        outputPath: '/tmp/out.mp4',
      );
      expect(args.first, '-hide_banner');
      expect(args, contains('/tmp/in.mp4'));
      expect(args, contains('-filter_complex'));
      final complex = args[args.indexOf('-filter_complex') + 1];
      expect(complex, contains('scale=1080:1920'));
      expect(complex, contains('pad=1080:1920'));
      expect(args, contains('libx264'));
      expect(args, contains('aac'));
      expect(args.last, '/tmp/out.mp4');
    });

    test('9:16 720p uses 720x1280', () {
      final args = FfmpegCommandBuilder.build(
        preset: const RenderPreset(ratio: Ratios.portrait, quality: '720p'),
        inputVideos: ['a.mp4'],
        outputPath: 'out.mp4',
      );
      final complex = args[args.indexOf('-filter_complex') + 1];
      expect(complex, contains('scale=720:1280'));
    });

    test('16:9 landscape uses 1920x1080 at 1080p', () {
      final ratio = Ratios.dimensions(Ratios.landscape, '1080p');
      expect((ratio.width, ratio.height), (1920, 1080));
      final args = FfmpegCommandBuilder.build(
        preset: const RenderPreset(ratio: Ratios.landscape, quality: '1080p'),
        inputVideos: ['a.mp4'],
        outputPath: 'out.mp4',
      );
      expect(
        args[args.indexOf('-filter_complex') + 1],
        contains('scale=1920:1080'),
      );
    });

    test('subtitle burn-in is placed after scale and before encoding', () {
      final args = FfmpegCommandBuilder.build(
        preset: const RenderPreset(),
        inputVideos: ['a.mp4'],
        outputPath: 'out.mp4',
        subtitlePath: '/s/sub.srt',
      );
      final complex = args[args.indexOf('-filter_complex') + 1];
      expect(complex, contains('ass='));
      final scaleIdx = complex.indexOf('scale=');
      final assIdx = complex.indexOf('ass=');
      expect(
        assIdx,
        greaterThan(scaleIdx),
        reason: 'subtitles must be applied last',
      );
    });

    test('speed applies setpts and atempo', () {
      final args = FfmpegCommandBuilder.build(
        preset: const RenderPreset(speed: 1.5),
        inputVideos: ['a.mp4'],
        outputPath: 'out.mp4',
      );
      final complex = args[args.indexOf('-filter_complex') + 1];
      expect(complex, contains('setpts=PTS/1.50'));
      expect(complex, contains('atempo=1.50'));
    });

    test('requires at least one input video', () {
      expect(
        () => FfmpegCommandBuilder.build(
          preset: const RenderPreset(),
          inputVideos: const [],
          outputPath: 'out.mp4',
        ),
        throwsArgumentError,
      );
    });

    test('path escaping keeps ass filename safe', () {
      var escaped = FfmpegCommandBuilder.filterEscape('/data/subs/my file.srt');
      expect(escaped.contains("'"), isFalse);
      escaped = FfmpegCommandBuilder.filterEscape(r"C:\vids\a.srt");
      expect(escaped.contains('\\'), isTrue);
    });
  });

  group('Ratios', () {
    test('computes dimensions for all presets', () {
      expect(Ratios.dimensions(Ratios.square, '1080p'), (
        width: 1080,
        height: 1080,
      ));
      expect(Ratios.dimensions(Ratios.fourFive, '1080p'), (
        width: 1080,
        height: 1350,
      ));
      expect(Ratios.dimensions(Ratios.portrait, '4K'), (
        width: 2160,
        height: 3840,
      ));
    });
  });
}
