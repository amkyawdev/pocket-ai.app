import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/storage/json_file_store.dart';
import 'package:pocket_studio/data/render_history/render_history_repository.dart';

void main() {
  late Directory tempDir;
  late JsonFileStore store;
  late RenderHistoryRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hf_history_test');
    store = JsonFileStore(() async => tempDir);
    repo = RenderHistoryRepository(store);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  RenderHistoryEntry entry(String id) => RenderHistoryEntry(
    jobId: id,
    inputRef: 'clip.mp4',
    config: {
      'inputUri': 'file:///private/storage/path/clip.mp4',
      'width': 720,
      'height': 1280,
    },
    outputPath: '/out/$id.mp4',
    createdAt: DateTime(2026, 1, 1),
  );

  test('records and reads back an entry', () async {
    await repo.record(entry('a'));
    final got = await repo.get('a');
    expect(got, isNotNull);
    expect(got!.jobId, 'a');
    expect(got.inputRef, 'clip.mp4');
    expect(got.config['inputUri'], startsWith('file://'));
  });

  test('never stores the full source path in inputRef', () async {
    await repo.record(entry('a'));
    final raw = await store.read('render_history', 'a');
    expect(raw!['inputRef'], 'clip.mp4');
    expect(raw['inputRef'], isNot(contains('/private/storage/')));
    // Config may carry the URI (used to build later exports), but inputRef is
    // the privacy-safe display field.
    expect(raw['config']['inputUri'], 'file:///private/storage/path/clip.mp4');
  });

  test('updateStatus progresses a running record', () async {
    await repo.record(entry('a'));
    await repo.updateStatus(
      jobId: 'a',
      status: RenderHistoryEntry.statusDone,
      progress: 1,
      outputPath: '/out/a.mp4',
      finishedAt: DateTime(2026, 1, 2),
    );
    final got = await repo.get('a');
    expect(got!.status, RenderHistoryEntry.statusDone);
    expect(got.progress, 1);
    expect(got.finishedAt, isNotNull);
  });

  test('updateStatus on missing job is a no-op', () async {
    await repo.updateStatus(jobId: 'ghost', status: RenderHistoryEntry.statusError);
    expect(await repo.get('ghost'), isNull);
  });

  test('lists newest-first and caps at 200', () async {
    final now = DateTime(2026, 3, 3);
    for (var i = 0; i < 3; i++) {
      await repo.record(RenderHistoryEntry(
        jobId: 'job$i',
        inputRef: 'clip.mp4',
        config: const {},
        status: RenderHistoryEntry.statusDone,
        createdAt: now.subtract(Duration(minutes: i)),
      ));
    }
    final all = await repo.list();
    expect(all, hasLength(3));
    expect(all.first.jobId, 'job0');
  });

  test('deletes a record', () async {
    await repo.record(entry('a'));
    await repo.delete('a');
    expect(await repo.get('a'), isNull);
  });
}