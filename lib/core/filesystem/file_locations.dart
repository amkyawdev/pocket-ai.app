import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Central, predictable on-device storage layout.
///
/// Everything is rooted under the app documents directory so it works on
/// Android and iOS without extra permissions:
///
/// ```text
/// <app documents>/
/// ├── media/          uploaded images & movies (gallery-like)
/// ├── documents/      imported SRT / TXT files
/// ├── subtitles/      parsed & edited subtitle files
/// ├── scripts/        generated recap scripts (JSON + .txt)
/// ├── projects/       project files (.json)
/// └── output/         exported videos
/// ```
///
/// On Android the renderer additionally targets the public
/// `Movies/pocketrecap` folder. A real MediaStore bridge is external setup;
/// see [publicRenderDirectory]. Until that bridge is configured, exports land
/// in `output/` (the honest, app-visible location).
class FileLocations {
  Future<Directory> _root() async => getApplicationDocumentsDirectory();

  Future<Directory> _ensure(Directory dir) async {
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> media() async =>
      _ensure(Directory('${(await _root()).path}/media'));

  Future<Directory> documents() async =>
      _ensure(Directory('${(await _root()).path}/documents'));

  Future<Directory> subtitles() async =>
      _ensure(Directory('${(await _root()).path}/subtitles'));

  Future<Directory> scripts() async =>
      _ensure(Directory('${(await _root()).path}/scripts'));

  Future<Directory> projects() async =>
      _ensure(Directory('${(await _root()).path}/projects'));

  Future<Directory> output() async =>
      _ensure(Directory('${(await _root()).path}/output'));

  Future<Directory> temp() async =>
      _ensure(Directory('${(await _root()).path}/tmp'));

  /// Where exported videos are written in this build. App-visible `output/`
  /// until a MediaStore bridge to the public folders is configured.
  Future<Directory> renderOutput() => output();

  /// Canonical public destination for finished videos on Android
  /// (`/storage/emulated/0/Movies/pocketrecap`). This is the target layout,
  /// not the active write path in this MVP build.
  String get publicRenderDirectoryLabel =>
      Platform.isAndroid ? 'Movies/pocketrecap' : 'Movies/Pocket Studio';

  /// Unique filename for a new media or output file.
  static String uniqueName(String stem, String extension) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '${stem}_$ts.$extension';
  }
}
