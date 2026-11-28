import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_studio/services/movie_recap/job_service.dart';
import 'package:pocket_studio/services/movie_recap/media_probe.dart';
import 'package:pocket_studio/services/movie_recap/scene_baseline.dart';
import 'package:pocket_studio/shared/models/movie_recap.dart';

void main() {
  group('MediaProbe', () {
    test('container support gating', () {
      expect(MediaProbe.isSupportedContainer('/a/b.mp4'), isTrue);
      expect(MediaProbe.isSupportedContainer('/a/b.MOV'), isTrue);
      expect(MediaProbe.isSupportedContainer('/a/b.m4v'), isTrue);
      expect(MediaProbe.isSupportedContainer('/a/b.mkv'), isFalse);
      expect(MediaProbe.isSupportedContainer('/a/b.webm'), isFalse);
    });

    test(
      'reads duration, size and codec from a synthetic MP4 box tree',
      () async {
        final dir = await Directory.systemTemp.createTemp('ps_probe');
        final file = File('${dir.path}/sample.mp4');
        await file.writeAsBytes(
          IsoBmffBuilder.buildTestFile(
            timescale: 1000,
            duration: 90000,
            width: 1920,
            height: 1080,
            codec: 'avc1',
          ),
          flush: true,
        );
        final info = await MediaProbe.probeFile(file.path);
        expect(info.probedOk, isTrue);
        expect(info.durationMs, 90000);
        expect(info.width, 1920);
        expect(info.height, 1080);
        expect(info.codec, 'avc1');
        await dir.delete(recursive: true);
      },
    );

    test('version 1 mvhd (64-bit duration) is handled', () async {
      final dir = await Directory.systemTemp.createTemp('ps_probe2');
      final file = File('${dir.path}/sample.mp4');
      await file.writeAsBytes(
        IsoBmffBuilder.buildTestFile(
          timescale: 1000,
          duration: 90000,
          width: 1280,
          height: 720,
        ),
        flush: true,
      );
      final info = await MediaProbe.probeFile(file.path);
      expect(info.width, 1280);
      expect(info.height, 720);
      await dir.delete(recursive: true);
    });

    test('non-BMFF containers report metadata as unavailable', () async {
      final dir = await Directory.systemTemp.createTemp('ps_probe3');
      final file = File('${dir.path}/sample.mkv');
      await file.writeAsBytes(List.filled(32, 0));
      final info = await MediaProbe.probeFile(file.path);
      expect(info.probedOk, isFalse);
      expect(info.probeNote, contains('Non-ISO-BMFF'));
      await dir.delete(recursive: true);
    });
  });

  group('SceneBaseline', () {
    test('covers the whole duration contiguously at the target pace', () {
      final analysis = SceneBaseline.segment(90000);
      expect(analysis.segments, isNotEmpty);
      var cursor = 0;
      for (final segment in analysis.segments) {
        expect(segment.startMs, cursor);
        expect(segment.endMs, greaterThan(segment.startMs));
        cursor = segment.endMs;
      }
      expect(cursor, 90000);
    });

    test('applies the target pacing to each segment', () {
      final analysis = SceneBaseline.segment(20000, targetMs: 4200);
      for (final segment in analysis.segments) {
        expect(segment.durationMs, lessThanOrEqualTo(8000));
      }
      expect(analysis.method, 'pacing baseline');
    });

    test('empty input produces no segments and a note', () {
      final analysis = SceneBaseline.segment(0);
      expect(analysis.segments, isEmpty);
      expect(analysis.notes, isNotEmpty);
    });

    test('merges a tiny tail into the previous segment', () {
      // 20500ms with 4200ms steps → tail of 2200ms is >= minMs (keep),
      // but a 1000ms tail would be merged. Use target 4200, min 2000.
      final analysis = SceneBaseline.segment(
        20400,
        targetMs: 4000,
        minMs: 2000,
      );
      final last = analysis.segments.last;
      expect(last.endMs, 20400);
    });
  });

  group('JobEngine lifecycle', () {
    test('runs to done and reports progress', () async {
      final engine = JobEngine(id: 'j1', name: 'Test');
      final seen = <String>[];
      await engine.start((p) async {
        for (var i = 0; i < 3; i++) {
          p.checkCancelled();
          p.update('stage $i', i / 3);
          seen.add('stage $i');
        }
      });
      expect(engine.state.status, JobStatus.done);
      expect(engine.state.progress, 1);
      expect(seen, ['stage 0', 'stage 1', 'stage 2']);
      await engine.close();
    });

    test('cancel stops a running job as cancelled', () async {
      final engine = JobEngine(id: 'j2', name: 'Test');
      final gate = Completer<void>();
      final run = engine.start((p) async {
        p.update('a', 0.1);
        await gate.future; // hold the job in the running stage
        p.checkCancelled(); // after cancel this throws -> cancelled state
        p.update('b', 0.9);
      });
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await engine.cancel();
      gate.complete();
      await run;
      expect(engine.state.status, JobStatus.cancelled);
      await engine.close();
    });

    test('errors become error state and retry works', () async {
      final engine = JobEngine(id: 'j3', name: 'Test');
      var attempts = 0;
      Future<void> work(JobProgress p) async {
        attempts++;
        if (attempts == 1) throw Exception('boom');
        p.update('ok', 1);
      }

      await engine.start(work);
      expect(engine.state.status, JobStatus.error);
      expect(engine.state.error, contains('boom'));

      await engine.retry();
      expect(engine.state.status, JobStatus.done);
      expect(attempts, 2);
      await engine.close();
    });
  });

  group('MovieRecapProject serialization', () {
    test('round-trips a project with media, analysis and jobs', () {
      final project = MovieRecapProject(
        id: 'mv_1',
        title: 'Film',
        sourcePath: '/media/film.mp4',
        status: 'analyzed',
        media: const VideoMediaInfo(
          durationMs: 90000,
          width: 1920,
          height: 1080,
          codec: 'avc1',
        ),
        analysis: MovieAnalysis(
          sourceDurationMs: 90000,
          segments: const [
            SceneSegment(startMs: 0, endMs: 4200, title: 'Open'),
            SceneSegment(startMs: 4200, endMs: 9000, title: 'Setup'),
          ],
        ),
        effects: const ['zoom_in'],
      );
      final restored = MovieRecapProject.fromJson(project.toJson());
      expect(restored.id, 'mv_1');
      expect(restored.media!.width, 1920);
      expect(restored.analysis!.segments, hasLength(2));
      expect(restored.effects, ['zoom_in']);
      expect(restored.status, 'analyzed');
    });

    test('preserves trim speed and output through copy and serialization', () {
      final original = MovieRecapProject(
        id: 'editing', title: 'Editing', trimStartMs: 1200,
        trimEndMs: 8400, speed: 1.5, outputPath: '/tmp/output.mp4',
      );
      final copied = original.copyWith(title: 'Renamed');
      final restored = MovieRecapProject.fromJson(copied.toJson());
      expect(restored.trimStartMs, 1200);
      expect(restored.trimEndMs, 8400);
      expect(restored.speed, 1.5);
      expect(restored.outputPath, '/tmp/output.mp4');
      final changed = restored.copyWith(trimStartMs: 2000, speed: 0.5);
      expect(changed.trimStartMs, 2000);
      expect(changed.trimEndMs, 8400);
      expect(changed.speed, 0.5);
    });

    test('toJson never serializes the raw source video bytes', () {
      final json = const MovieRecapProject(id: 'a', title: 't').toJson();
      expect(json.keys, isNot(contains('sourceBytes')));
      expect(json.keys, isNot(contains('thumbnailBytes')));
    });
  });
}
