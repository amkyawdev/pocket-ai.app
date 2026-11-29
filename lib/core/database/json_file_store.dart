import 'dart:convert';
import 'dart:io';

/// Minimal, dependency-free JSON document store.
///
/// Each "collection" is a directory of `.json` files. Reads are async and
/// defensive: a corrupt file is surfaced as a [FormatException] so the caller
/// can decide whether to strip it instead of crashing.
class JsonFileStore {
  JsonFileStore(this._root);

  final Future<Directory> Function() _root;

  Future<Directory> _collection(String collection) async {
    final root = await _root();
    final dir = Directory('${root.path}/$collection');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  File _file(Directory collection, String id) =>
      File('${collection.path}/$id.json');

  Future<void> write(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    final dir = await _collection(collection);
    await _file(dir, id).writeAsString(jsonEncode(data), flush: true);
  }

  Future<Map<String, dynamic>?> read(String collection, String id) async {
    final dir = await _collection(collection);
    final file = _file(dir, id);
    if (!await file.exists()) return null;
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object.');
    }
    return decoded;
  }

  Future<List<Map<String, dynamic>>> list(String collection) async {
    final dir = await _collection(collection);
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    final results = <Map<String, dynamic>>[];
    for (final file in files) {
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) {
          results.add({...decoded, '_file': file.path});
        }
      } on FormatException {
        // Skip unreadable entries; the UI can flag them later if needed.
      }
    }
    results.sort((a, b) {
      final at = a['updatedAt'] as String?;
      final bt = b['updatedAt'] as String?;
      if (at != null && bt != null) return bt.compareTo(at);
      return 0;
    });
    return results;
  }

  Future<void> delete(String collection, String id) async {
    final dir = await _collection(collection);
    final file = _file(dir, id);
    if (await file.exists()) await file.delete();
  }

  Future<bool> exists(String collection, String id) async {
    final dir = await _collection(collection);
    return _file(dir, id).exists();
  }
}
