import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/transformer/media_engine_models.dart';

/// Verifies the Dart side of the native bridge payload contracts. Field names
/// here must match the Kotlin side (see docs/media_engine.md).
void main() {
  group('MediaEngineCapabilities.fromMap', () {
    test('decodes the native capabilities payload', () {
      final caps = MediaEngineCapabilities.fromMap({
        'platform': 'android',
        'media3Version': '1.9.4',
        'deviceSdkInt': 35,
        'glesVersion': '3.2',
        'openglSupported': true,
        'codecs': {
          'videoEncoders': ['video/avc', 'video/hevc'],
          'videoDecoders': ['video/avc'],
          'audioEncoders': ['audio/mp4a-latm'],
          'audioDecoders': ['audio/mp4a-latm'],
          'avc': {
            'available': true,
            'name': 'c2.android.avc.encoder',
            'hardware': true,
            'software': false,
            'maxWidth': 4096,
            'maxHeight': 4096,
            'maxFps': 60,
          },
          'aac': {'available': true, 'hardware': true, 'software': false, 'maxWidth': -1, 'maxHeight': -1, 'maxFps': -1},
        },
        'notes': ['H.264 available'],
      });
      expect(caps.media3Version, '1.9.4');
      expect(caps.glesVersion, '3.2');
      expect(caps.openglSupported, isTrue);
      expect(caps.h264Supported, isTrue);
      expect(caps.avc!.maxWidth, 4096);
      expect(caps.videoEncoders, contains('video/avc'));
    });

    test('decodes a missing-encoder payload without crashing', () {
      final caps = MediaEngineCapabilities.fromMap({
        'platform': 'android',
        'media3Version': '1.9.4',
        'codecs': {'avc': {'available': false}},
      });
      expect(caps.h264Supported, isFalse);
      expect(caps.avc!.hardware, isFalse);
    });
  });

  group('MediaInfo.fromMap', () {
    test('decodes tracks and metadata', () {
      final info = MediaInfo.fromMap({
        'uri': 'content://media/external/video/media/5',
        'durationMs': 12000,
        'width': 1920,
        'height': 1080,
        'rotationDegrees': 0,
        'container': 'video/mp4',
        'fileSizeBytes': 1024 * 1024,
        'trackCount': 2,
        'tracks': [
          {'index': 0, 'mimeType': 'video/avc', 'trackType': 'video', 'codec': 'AVC'},
          {'index': 1, 'mimeType': 'audio/mp4a-latm', 'trackType': 'audio'},
        ],
        'hasVideo': true,
        'hasAudio': true,
      });
      expect(info.durationMs, 12000);
      expect(info.tracks, hasLength(2));
      expect(info.tracks.first.codec, 'AVC');
      expect(info.probedOk, isTrue);
    });
  });

  group('MediaEngineJob status', () {
    test('maps native status strings to the enum', () {
      expect(MediaEngineJobStatus.fromString('done'), MediaEngineJobStatus.done);
      expect(MediaEngineJobStatus.fromString('error'), MediaEngineJobStatus.error);
      expect(MediaEngineJobStatus.fromString('cancelled'), MediaEngineJobStatus.cancelled);
      expect(MediaEngineJobStatus.fromString('running'), MediaEngineJobStatus.running);
      expect(MediaEngineJobStatus.fromString(null), MediaEngineJobStatus.notFound);
      expect(MediaEngineJobStatus.fromString('bogus'), MediaEngineJobStatus.notFound);
    });

    test('decodes a completed job with validation', () {
      final job = MediaEngineJob.fromMap({
        'jobId': 'abc',
        'status': 'done',
        'progress': 1.0,
        'outputPath': '/out/o.mp4',
        'validation': {
          'ok': true,
          'sizeBytes': 512,
          'width': 720,
          'height': 1280,
          'durationMs': 5000,
          'videoMimeType': 'video/avc',
        },
      });
      expect(job.isActive, isFalse);
      expect(job.validation!.ok, isTrue);
      expect(job.validation!.width, 720);
    });

    test('round-trips through toJson', () {
      final job = MediaEngineJob.fromMap({
        'jobId': 'abc',
        'status': 'error',
        'progress': 0.4,
        'error': 'decode_failed: no such track',
        'errorCode': 'decode_failed',
        'startedAtMs': 1,
      });
      final json = job.toJson();
      expect(json['status'], 'error');
      expect(json['errorCode'], 'decode_failed');
      expect(json['progress'], 0.4);
    });

    test('isActive reflects running status', () {
      final job = MediaEngineJob.fromMap({'jobId': 'x', 'status': 'running', 'progress': 0.5});
      expect(job.isActive, isTrue);
    });
  });

  group('OutputValidation', () {
    test('missing map is an invalid validation', () {
      expect(OutputValidation.fromMap(null).ok, isFalse);
    });
  });

  group('MediaEngineException', () {
    test('carries a code and a message', () {
      const e = MediaEngineException(MediaEngineErrorCode.invalidConfig, 'bad');
      expect(e.code, 'invalid_config');
      expect(e.toString(), contains('invalid_config'));
    });
  });
}