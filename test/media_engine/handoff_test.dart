import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/media/transformer/media_engine_handoff.dart';

void main() {
  group('MediaEngineHandoff.positionForOffset', () {
    test('top third maps to top (2)', () {
      expect(MediaEngineHandoff.positionForOffset(0.0), 2);
      expect(MediaEngineHandoff.positionForOffset(0.2), 2);
      expect(MediaEngineHandoff.positionForOffset(0.32), 2);
    });

    test('middle third maps to center (1)', () {
      expect(MediaEngineHandoff.positionForOffset(0.33), 1);
      expect(MediaEngineHandoff.positionForOffset(0.5), 1);
      expect(MediaEngineHandoff.positionForOffset(0.66), 1);
    });

    test('bottom third maps to bottom (0)', () {
      expect(MediaEngineHandoff.positionForOffset(0.67), 0);
      expect(MediaEngineHandoff.positionForOffset(0.9), 0);
      expect(MediaEngineHandoff.positionForOffset(1.0), 0);
    });
  });

  test('handoff carries the clip and subtitle', () {
    const h = MediaEngineHandoff(
      inputPath: '/tmp/in.mp4',
      subtitleText: 'Hello',
      subtitlePosition: 2,
      subtitleFontSize: 42,
    );
    expect(h.inputPath, '/tmp/in.mp4');
    expect(h.subtitleText, 'Hello');
    expect(h.subtitlePosition, 2);
    expect(h.subtitleFontSize, 42);
  });
}