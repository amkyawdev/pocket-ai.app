import 'package:pocket_studio/core/database/json_file_store.dart';
import 'package:pocket_studio/domain/project/project.dart';

/// Persists recap projects as JSON documents under the app storage layout.
class ProjectRepository {
  ProjectRepository(this._store);

  static const collection = 'projects';
  final JsonFileStore _store;

  Future<List<Project>> list() async {
    final raws = await _store.list(collection);
    return [for (final raw in raws) Project.fromJson(raw)];
  }

  Future<Project> create({
    required String title,
    String? source,
    String? sourceType,
    String language = 'en',
    String? modelId,
  }) async {
    final now = DateTime.now();
    final project = Project(
      id: 'p_${now.millisecondsSinceEpoch.toRadixString(16)}',
      title: title,
      source: source,
      sourceType: sourceType,
      status: 'ready',
      createdAt: now,
      updatedAt: now,
      language: language,
      modelId: modelId,
    );
    await _store.write(collection, project.id, project.toJson());
    return project;
  }

  Future<Project> save(Project project) async {
    await _store.write(collection, project.id, project.toJson());
    return project;
  }

  Future<void> delete(String id) => _store.delete(collection, id);
}
