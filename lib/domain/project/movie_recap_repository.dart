import 'package:pocket_studio/core/database/json_file_store.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/core/model/recap_script.dart';

/// Persists automatic movie recap projects and their generated scripts.
class MovieRecapRepository {
  MovieRecapRepository(this._store);

  static const projectsCollection = 'movie_projects';
  static const scriptsCollection = 'movie_scripts';

  final JsonFileStore _store;

  Future<MovieRecapProject> create({
    required String title,
    String? sourcePath,
    String? sourceName,
    String? transcript,
    VideoMediaInfo? media,
  }) async {
    final now = DateTime.now();
    final project = MovieRecapProject(
      id: 'mv_${now.millisecondsSinceEpoch.toRadixString(16)}',
      title: title,
      sourcePath: sourcePath,
      sourceName: sourceName,
      transcript: transcript,
      status: media == null ? 'draft' : 'imported',
      createdAt: now,
      updatedAt: now,
      media: media,
    );
    await _save(project);
    return project;
  }

  Future<List<MovieRecapProject>> list() async {
    final raws = await _store.list(projectsCollection);
    return [for (final raw in raws) MovieRecapProject.fromJson(raw)];
  }

  Future<MovieRecapProject?> get(String id) async {
    final raw = await _store.read(projectsCollection, id);
    return raw == null ? null : MovieRecapProject.fromJson(raw);
  }

  Future<MovieRecapProject> update(MovieRecapProject project) async {
    final updated = project.copyWith(updatedAt: DateTime.now());
    await _save(updated);
    return updated;
  }

  Future<void> delete(String id) => _store.delete(projectsCollection, id);

  Future<void> saveScript(String projectId, RecapScript script) =>
      _store.write(scriptsCollection, projectId, script.toJson());

  Future<RecapScript?> getScript(String projectId) async {
    final raw = await _store.read(scriptsCollection, projectId);
    return raw == null ? null : RecapScript.fromJson(raw);
  }

  Future<void> _save(MovieRecapProject project) =>
      _store.write(projectsCollection, project.id, project.toJson());
}
