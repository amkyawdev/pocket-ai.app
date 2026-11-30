import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/database/json_file_store.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle_overlay_repository.dart';

void main() {
  late Directory tempDir;
  late SubtitleOverlayRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('overlay_repo');
    repo = SubtitleOverlayRepository(JsonFileStore(() async => tempDir));
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('saves and loads overlay settings', () async {
    await repo.save('project-1', {
      'enabled': true,
      'offsetX': 0.2,
      'offsetY': 0.8,
      'scale': 1.2,
      'fontFamily': 'Serif',
      'fontSize': 18,
      'bold': true,
      'italic': false,
      'colorValue': 0xFFFFFFFF,
      'background': true,
      'alignment': 1,
    });
    final data = await repo.load('project-1');
    expect(data, isNotNull);
    expect(data!['offsetY'], 0.8);
    expect(data['fontFamily'], 'Serif');
    expect(data['scale'], 1.2);
  });

  test('missing key returns null', () async {
    expect(await repo.load('nope'), isNull);
  });

  test('keys with unsafe characters are sanitised', () async {
    await repo.save('a/b c:d', {'enabled': false});
    final data = await repo.load('a/b c:d');
    expect(data, isNotNull);
    expect(data!['enabled'], false);
  });
}
