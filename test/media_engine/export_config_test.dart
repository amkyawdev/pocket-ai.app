import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/transformer/export_config.dart';
import 'package:pocket_studio/media/transformer/media_engine_models.dart';

void main() {
  group('ExportConfig.create validation', () {
    Map<String, Object> args() => {
      'inputUri': 'content://media/external/video/media/123',
      'outputPath': '/data/user/0/app/files/output/out.mp4',
    };

    test('validates and builds a config', () {
      final c = ExportConfig.create(
        inputUri: args()['inputUri'] as String,
        outputPath: args()['outputPath'] as String,
      );
      expect(c.inputUri, args()['inputUri']);
      expect(c.hasTrim, isFalse);
      expect(c.hasTargetSize, isFalse);
      expect(c.fps, 30);
    });

    test('rejects a bare path without a URI scheme', () {
      expect(
        () => ExportConfig.create(
          inputUri: '/data/user/0/x.mp4',
          outputPath: 'o.mp4',
        ),
        throwsA(
          isA<MediaEngineException>().having(
            (e) => e.code,
            'code',
            MediaEngineErrorCode.invalidUri,
          ),
        ),
      );
    });

    test('rejects empty output path', () {
      expect(
        () => ExportConfig.create(inputUri: 'content://x/y', outputPath: '  '),
        throwsA(isA<MediaEngineException>()),
      );
    });

    test('accepts file:// URIs', () {
      final c = ExportConfig.create(
        inputUri: 'file:///data/x.mp4',
        outputPath: 'o.mp4',
      );
      expect(c.inputUri, 'file:///data/x.mp4');
    });

    test('rejects endMs <= startMs', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          startMs: 5000,
          endMs: 5000,
        ),
        throwsA(
          isA<MediaEngineException>().having(
            (e) => e.code,
            'code',
            MediaEngineErrorCode.invalidConfig,
          ),
        ),
      );
    });

    test('accepts a valid trim range', () {
      final c = ExportConfig.create(
        inputUri: 'file:///x.mp4',
        outputPath: 'o.mp4',
        startMs: 1000,
        endMs: 4000,
      );
      expect(c.hasTrim, isTrue);
      expect(c.endMs, 4000);
    });

    test('rejects negative start', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          startMs: -1,
        ),
        throwsA(isA<MediaEngineException>()),
      );
    });

    test('rejects odd output dimensions (encoder alignment)', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          width: 719,
          height: 1280,
        ),
        throwsA(
          isA<MediaEngineException>().having(
            (e) => e.code,
            'code',
            MediaEngineErrorCode.invalidConfig,
          ),
        ),
      );
    });

    test('accepts even dimensions', () {
      final c = ExportConfig.create(
        inputUri: 'file:///x.mp4',
        outputPath: 'o.mp4',
        width: 720,
        height: 1280,
      );
      expect(c.width, 720);
      expect(c.hasTargetSize, isTrue);
    });

    test('rejects width set with height unset', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          width: 720,
        ),
        throwsA(isA<MediaEngineException>()),
      );
    });

    test('rejects fps out of range', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          fps: 0,
        ),
        throwsA(isA<MediaEngineException>()),
      );
    });
  });

  group('ExportConfig URI normalization', () {
    test('converts a bare path to a file URI', () {
      expect(
        ExportConfig.toUriInput('/data/user/0/my video.mp4'),
        'file:///data/user/0/my%20video.mp4',
      );
    });

    test('keeps content/file URIs unchanged', () {
      expect(
        ExportConfig.toUriInput('content://media/external/video/media/9'),
        'content://media/external/video/media/9',
      );
      const f = 'file:///data/x.mp4';
      expect(ExportConfig.toUriInput(f), f);
    });
  });

  group('inputRef (privacy-aware)', () {
    test('derives file name from a full path', () {
      final c = ExportConfig.create(
        inputUri: 'file:///data/user/0/clip_A.mp4',
        outputPath: 'o.mp4',
      );
      expect(c.inputRef, 'clip_A.mp4');
    });

    test('derives last segment from a content URI', () {
      final c = ExportConfig.create(
        inputUri: 'content://media/external/video/media/42',
        outputPath: 'o.mp4',
      );
      expect(c.inputRef, '42');
    });

    test('never leaks directory structure', () {
      final c = ExportConfig.create(
        inputUri: 'file:///private/storage/secret/path/video.mp4',
        outputPath: 'o.mp4',
      );
      expect(c.inputRef, 'video.mp4');
    });
  });

  group('toBridgeMap', () {
    test('produces the stable channel shape', () {
      final c = ExportConfig.create(
        inputUri: 'file:///tmp/in.mp4',
        outputPath: '/out/o.mp4',
        startMs: 0,
        endMs: 0,
        width: 0,
        height: 0,
      );
      final map = c.toBridgeMap();
      expect(map['inputUri'], 'file:///tmp/in.mp4');
      expect(map['outputPath'], '/out/o.mp4');
      expect(map['startMs'], 0);
      expect(map['endMs'], 0);
      expect(map['width'], 0);
      expect(map['height'], 0);
      expect(map['fps'], 30);
    });
  });

  group('burn-in subtitle config', () {
    test('rejects burn-in without explicit dimensions', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          subtitleText: 'Hi',
        ),
        throwsA(isA<MediaEngineException>()),
      );
    });

    test('accepts burn-in with dimensions and includes it in the bridge map', () {
      final c = ExportConfig.create(
        inputUri: 'file:///x.mp4',
        outputPath: 'o.mp4',
        width: 720,
        height: 1280,
        subtitleText: 'Hello',
        subtitleFontSize: 40,
        subtitlePosition: 2,
      );
      expect(c.hasBurnInSubtitle, isTrue);
      final m = c.toBridgeMap();
      expect(m['subtitleText'], 'Hello');
      expect(m['subtitleFontSize'], 40);
      expect(m['subtitlePosition'], 2);
    });

    test('blank subtitle means no burn-in', () {
      final c = ExportConfig.create(
        inputUri: 'file:///x.mp4',
        outputPath: 'o.mp4',
        subtitleText: '   ',
      );
      expect(c.hasBurnInSubtitle, isFalse);
    });

    test('rejects an out-of-range subtitle position', () {
      expect(
        () => ExportConfig.create(
          inputUri: 'file:///x.mp4',
          outputPath: 'o.mp4',
          width: 720,
          height: 1280,
          subtitleText: 'x',
          subtitlePosition: 3,
        ),
        throwsA(isA<MediaEngineException>()),
      );
    });
  });

}