import 'package:pocket_studio/domain/project/movie_recap.dart';

/// Deterministic baseline scene/timeline segmentation.
///
/// Real scene detection needs frame analysis (a model or a media backend); this
/// baseline produces a contiguous shot timeline at a genre-style pacing so the
/// recap pipeline has an editable structure to work with *honestly*: the method
/// is reported as 'pacing baseline', not AI detection.
class SceneBaseline {
  SceneBaseline._();

  static MovieAnalysis segment(
    int durationMs, {
    int targetMs = 4200,
    int minMs = 2000,
    int maxMs = 8000,
  }) {
    if (durationMs <= 0) {
      return MovieAnalysis(
        sourceDurationMs: 0,
        segments: const [],
        method: 'pacing baseline',
        notes: const ['No duration available — nothing to segment.'],
      );
    }
    final step = targetMs.clamp(minMs, maxMs);
    final segments = <SceneSegment>[];
    var cursor = 0;
    while (cursor < durationMs) {
      var end = cursor + step;
      if (end > durationMs) {
        final tail = durationMs - cursor;
        if (tail < minMs && segments.isNotEmpty) {
          // Merge a tiny tail into the previous segment to avoid flicker cuts.
          final last = segments.last;
          segments[segments.length - 1] = SceneSegment(
            startMs: last.startMs,
            endMs: durationMs,
            title: last.title,
            kind: last.kind,
            selected: last.selected,
            score: last.score,
          );
          break;
        }
        end = durationMs;
      }
      segments.add(
        SceneSegment(
          startMs: cursor,
          endMs: end,
          title: 'Scene ${segments.length + 1}',
          kind: 'shot',
          score: 0.5,
        ),
      );
      cursor = end;
    }
    return MovieAnalysis(
      sourceDurationMs: durationMs,
      segments: segments,
      method: 'pacing baseline',
      notes: const [
        'Baseline segmentation (fixed pacing). True shot detection needs a '
            'vision model or a media backend — it is never claimed here.',
      ],
    );
  }
}
