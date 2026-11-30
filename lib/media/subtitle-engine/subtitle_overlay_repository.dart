import 'package:pocket_studio/core/database/json_file_store.dart';

/// Durable storage for the editor's movable subtitle overlay + style, keyed by
/// project id (or a stable fallback). Stored as JSON under
/// `documents/subtitle_overlays/<key>.json` via the shared [JsonFileStore], so
/// the overlay survives an app restart.
class SubtitleOverlayRepository {
  SubtitleOverlayRepository(this._store);

  final JsonFileStore _store;
  static const _collection = 'subtitle_overlays';

  Future<Map<String, dynamic>?> load(String key) =>
      _store.read(_collection, _safeKey(key));

  Future<void> save(String key, Map<String, dynamic> data) =>
      _store.write(_collection, _safeKey(key), data);

  Future<void> delete(String key) => _store.delete(_collection, _safeKey(key));

  static String _safeKey(String key) {
    final safe = key.replaceAll(RegExp(r'[^\w.-]+'), '_');
    return safe.isEmpty ? 'default' : safe;
  }
}