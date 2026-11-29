import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/domain/timeline/timeline_controller.dart';
import 'package:pocket_studio/domain/timeline/timeline.dart';

void main() {
  test('replaceTrackClips puts subtitle cues on the timeline', () {
    final controller = TimelineController();
    controller.replaceTrackClips(ClipType.subtitle, [
      const TimelineClip(
        id: 'sub_1',
        type: ClipType.subtitle,
        label: 'Hello',
        startMs: 0,
        durationMs: 1000,
      ),
      const TimelineClip(
        id: 'sub_2',
        type: ClipType.subtitle,
        label: 'World',
        startMs: 1200,
        durationMs: 800,
      ),
    ]);
    final track =
        controller.model.tracks.firstWhere((t) => t.type == ClipType.subtitle);
    expect(track.clips.length, 2);
    expect(track.clips.first.label, 'Hello');
    // Controller keeps at least the default 30s timeline; cues extend within it.
    expect(controller.model.durationMs, greaterThanOrEqualTo(2000));
    controller.dispose();
  });

  test('replaceTrackClips replaces previous cues (no duplicates)', () {
    final controller = TimelineController();
    controller.replaceTrackClips(ClipType.subtitle, [
      const TimelineClip(
        id: 'sub_1',
        type: ClipType.subtitle,
        label: 'One',
        startMs: 0,
        durationMs: 1000,
      ),
    ]);
    controller.replaceTrackClips(ClipType.subtitle, [
      const TimelineClip(
        id: 'sub_1',
        type: ClipType.subtitle,
        label: 'One updated',
        startMs: 0,
        durationMs: 1000,
      ),
    ]);
    final track =
        controller.model.tracks.firstWhere((t) => t.type == ClipType.subtitle);
    expect(track.clips.length, 1);
    expect(track.clips.single.label, 'One updated');
    controller.dispose();
  });
}
