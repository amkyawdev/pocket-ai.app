import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_studio/domain/timeline/timeline_editor.dart';
import 'package:pocket_studio/domain/timeline/timeline.dart';

final _clip = TimelineClip(
  id: 'c1',
  type: ClipType.video,
  label: 'Clip',
  startMs: 0,
  durationMs: 10000,
  colorSeed: 1,
);

void main() {
  TimelineModel _model() =>
      const TimelineModel(tracks: [], durationMs: 0).upsert(_clip);

  group('TimelineEditor', () {
    test('adds and removes clips', () {
      final withClip = _model();
      expect(withClip.allClips(), hasLength(1));
      final without = TimelineEditor.removeClip(withClip, 'c1');
      expect(without.allClips(), isEmpty);
    });

    test('split divides a clip at the playhead and keeps timing', () {
      final result = TimelineEditor.splitClip(_model(), 'c1', 4000);
      expect(result.right, isNotNull);
      final clips = result.model.allClips();
      expect(clips, hasLength(2));
      final left = clips.firstWhere((c) => c.id == 'c1');
      final right = clips.firstWhere((c) => c.id != 'c1');
      expect(left.durationMs, 4000);
      expect(right.startMs, 4000);
      expect(right.endMs, 10000);
    });

    test('split is a no-op outside the clip range', () {
      final result = TimelineEditor.splitClip(_model(), 'c1', 20000);
      expect(result.right, isNull);
      expect(result.model.allClips(), hasLength(1));
    });

    test('trim clamps boundaries and updates duration', () {
      final trimmed = TimelineEditor.trimClip(
        _model(),
        'c1',
        startMs: 1000,
        endMs: 6000,
      );
      final clip = trimmed.clipById('c1')!;
      expect(clip.startMs, 1000);
      expect(clip.durationMs, 5000);
    });

    test('invalid trim is ignored', () {
      final before = _model();
      final after = TimelineEditor.trimClip(
        before,
        'c1',
        startMs: 6000,
        endMs: 1000,
      );
      expect(after.clipById('c1')!.durationMs, 10000);
    });

    test('move relocates a clip', () {
      final moved = TimelineEditor.moveClip(_model(), 'c1', 8000);
      expect(moved.clipById('c1')!.startMs, 8000);
    });

    test('filter applies to the selected clip', () {
      final filtered = TimelineEditor.applyFilter(_model(), 'c1', 'Vivid');
      expect(filtered.clipById('c1')!.filter, 'Vivid');
    });

    test('model duration grows with the last clip end', () {
      final model = TimelineEditor.moveClip(_model(), 'c1', 50000);
      expect(model.durationMs, 60000);
    });
  });
}
