import 'package:pocket_studio/core/database/json_file_store.dart';

/// One durable render-history record for a native media-engine export.
///
/// Persisted as JSON under `documents/render_history/<jobId>.json`. Stores
/// only a privacy-aware [inputRef] (the source file name), never the media
/// contents or the full source path.
class RenderHistoryEntry {
  const RenderHistoryEntry({
    required this.jobId,
    required this.inputRef,
    required this.config,
    this.outputPath,
    this.status = statusRunning,
    this.progress = 0,
    this.error,
    this.errorCode,
    required this.createdAt,
    this.finishedAt,
  });

  static const statusRunning = 'running';
  static const statusDone = 'done';
  static const statusError = 'error';
  static const statusCancelled = 'cancelled';

  final String jobId;
  final String inputRef;
  final Map<String, dynamic> config;
  final String? outputPath;
  final String status;
  final double progress;
  final String? error;
  final String? errorCode;
  final DateTime createdAt;
  final DateTime? finishedAt;

  bool get isDone => status == statusDone;

  RenderHistoryEntry copyWith({
    String? status,
    double? progress,
    String? outputPath,
    String? error,
    String? errorCode,
    DateTime? finishedAt,
  }) => RenderHistoryEntry(
    jobId: jobId,
    inputRef: inputRef,
    config: config,
    outputPath: outputPath ?? this.outputPath,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    error: error ?? this.error,
    errorCode: errorCode ?? this.errorCode,
    createdAt: createdAt,
    finishedAt: finishedAt ?? this.finishedAt,
  );

  Map<String, dynamic> toJson() => {
    'jobId': jobId,
    'inputRef': inputRef,
    'config': config,
    'outputPath': outputPath,
    'status': status,
    'progress': progress,
    'error': error,
    'errorCode': errorCode,
    'createdAt': createdAt.toIso8601String(),
    'finishedAt': finishedAt?.toIso8601String(),
  };

  factory RenderHistoryEntry.fromJson(Map<String, dynamic> json) =>
      RenderHistoryEntry(
        jobId: json['jobId'] as String? ?? '',
        inputRef: json['inputRef'] as String? ?? 'media',
        config: json['config'] is Map
            ? Map<String, dynamic>.from(json['config'] as Map)
            : const {},
        outputPath: json['outputPath'] as String?,
        status: json['status'] as String? ?? statusDone,
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        error: json['error'] as String?,
        errorCode: json['errorCode'] as String?,
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        finishedAt: json['finishedAt'] is String
            ? DateTime.tryParse(json['finishedAt'] as String)
            : null,
      );
}

/// Reuses the app's [JsonFileStore] (rooted in the documents directory) as a
/// minimal durable store for native render-history records.
class RenderHistoryRepository {
  RenderHistoryRepository(this._store);
  static const _collection = 'render_history';

  final JsonFileStore _store;

  Future<void> record(RenderHistoryEntry entry) =>
      _store.write(_collection, entry.jobId, entry.toJson());

  Future<void> updateStatus({
    required String jobId,
    required String status,
    double? progress,
    String? outputPath,
    String? error,
    String? errorCode,
    DateTime? finishedAt,
  }) async {
    final current = await get(jobId);
    if (current == null) return;
    await _store.write(_collection, jobId, current.copyWith(
      status: status,
      progress: progress,
      outputPath: outputPath,
      error: error,
      errorCode: errorCode,
      finishedAt: finishedAt,
    ).toJson());
  }

  Future<RenderHistoryEntry?> get(String jobId) async {
    final json = await _store.read(_collection, jobId);
    return json == null ? null : RenderHistoryEntry.fromJson(json);
  }

  Future<List<RenderHistoryEntry>> list() async {
    final rows = await _store.list(_collection);
    final entries = <RenderHistoryEntry>[];
    for (final row in rows) {
      row.remove('_file');
      entries.add(RenderHistoryEntry.fromJson(row));
    }
    entries.sort((a, b) {
      final at = a.finishedAt ?? a.createdAt;
      final bt = b.finishedAt ?? b.createdAt;
      return bt.compareTo(at);
    });
    // Trim in-memory growth defensively (max 200 records in the list view).
    return entries.take(200).toList();
  }

  Future<void> delete(String jobId) => _store.delete(_collection, jobId);
}