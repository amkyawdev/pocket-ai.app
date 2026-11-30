import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/feature/images/image_edit_settings.dart';

void main() {
  group('ImageEditSettings.colorMatrix', () {
    test('defaults are an identity matrix', () {
      const s = ImageEditSettings();
      final m = s.colorMatrix();
      expect(m, hasLength(20));
      const identity = [
        1.0, 0.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ];
      for (var i = 0; i < 20; i++) {
        expect(m[i], closeTo(identity[i], 0.001));
      }
    });

    test('mono collapses channels to luminance', () {
      const s = ImageEditSettings(filter: 'mono');
      final m = s.colorMatrix();
      // R row == G row == B row for a pure greyscale matrix.
      for (var c = 0; c < 3; c++) {
        expect(m[c], closeTo(m[5 + c], 0.001));
        expect(m[c], closeTo(m[10 + c], 0.001));
      }
      expect(m[4], closeTo(m[9], 0.001));
    });

    test('brightness shifts the translation column', () {
      const s = ImageEditSettings(brightness: 0.5);
      final m = s.colorMatrix();
      expect(m[4], closeTo(127.5, 0.5));
      expect(m[9], closeTo(127.5, 0.5));
      expect(m[14], closeTo(127.5, 0.5));
    });

    test('rotate cycles quarter turns', () {
      var s = const ImageEditSettings();
      for (var i = 0; i < 4; i++) {
        s = s.rotate();
      }
      expect(s.rotationQuarterTurns, 0);
    });

    test('toJson/fromJson round-trips', () {
      const s = ImageEditSettings(
        brightness: 0.2,
        contrast: 1.3,
        saturation: 0.7,
        rotationQuarterTurns: 2,
        filter: 'warm',
      );
      final back = ImageEditSettings.fromJson(s.toJson());
      expect(back.brightness, 0.2);
      expect(back.contrast, 1.3);
      expect(back.saturation, 0.7);
      expect(back.rotationQuarterTurns, 2);
      expect(back.filter, 'warm');
    });
  });

  group('crop geometry', () {
    test('original keeps the full image', () {
      final r = ImageEditSettings.centerCropRect(400, 300, 'original');
      expect(r.left, 0);
      expect(r.top, 0);
      expect(r.width, 400);
      expect(r.height, 300);
    });

    test('square crop is centred', () {
      final r = ImageEditSettings.centerCropRect(400, 300, '1:1');
      expect(r.width, 300);
      expect(r.height, 300);
      expect(r.left, 50);
      expect(r.top, 0);
    });

    test('landscape output preserves aspect and long edge', () {
      final s = ImageEditSettings.outputSizeFor(400, 300, '16:9', 1080);
      expect(s.width, 1080);
      expect(s.height, 608);
      expect(s.width / s.height, closeTo(16 / 9, 0.01));
    });

    test('portrait output preserves aspect', () {
      final s = ImageEditSettings.outputSizeFor(400, 300, '9:16', 720);
      expect(s.height, 720);
      expect(s.width, 405);
    });
  });

}
