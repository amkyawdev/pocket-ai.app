import 'dart:async';

import 'package:pocket_studio/domain/project/movie_recap.dart';

enum JobStatus { queued, running, done, error, cancelled }

/// Snapshot of a running job emitted on [JobEngine.stream].
class JobState {
  const JobState({
    required this.id,
    required this.name,
    required this.status,
    this.stage = '',
    this.progress = 0,
    this.error,
  });

  final String id;
  final String name;
  final JobStatus status;
  final String stage;
  final double progress;
  final String? error;

  bool get finished =>
      status == JobStatus.done ||
      status == JobStatus.error ||
      status == JobStatus.cancelled;

  JobState copyWith({
    JobStatus? status,
    String? stage,
    double? progress,
    String? error,
    bool clearError = false,
  }) => JobState(
    id: id,
    name: name,
    status: status ?? this.status,
    stage: stage ?? this.stage,
    progress: progress ?? this.progress,
    error: clearError ? null : (error ?? this.error),
  );

  PersistedJob toPersisted(String projectId) => PersistedJob(
    id: id,
    projectId: projectId,
    name: name,
    stage: stage,
    status: _statusName(status),
    progress: progress,
    error: error,
    createdAt: DateTime.now(),
  );

  static String _statusName(JobStatus s) => switch (s) {
    JobStatus.queued => 'queued',
    JobStatus.running => 'running',
    JobStatus.done => 'done',
    JobStatus.error => 'error',
    JobStatus.cancelled => 'cancelled',
  };
}

class JobCancelledException implements Exception {
  @override
  String toString() => 'Job was cancelled.';
}

/// Progress handle given to a job's work function.
class JobProgress {
  JobProgress({required this.report, required this.isCancelled});

  final void Function(String stage, double progress, [String? log]) report;
  final bool Function() isCancelled;

  void update(String stage, double progress, [String? log]) =>
      report(stage, progress.clamp(0, 1), log ?? '');

  /// Throws [JobCancelledException] when the user cancelled the job.
  void checkCancelled() {
    if (isCancelled()) throw JobCancelledException();
  }
}

/// Small async job engine: start → progress events → done/error/cancelled,
/// with retry. Backs the Automatic Editing Engine and other long tasks.
class JobEngine {
  JobEngine({required this.id, required this.name});

  final String id;
  final String name;

  final StreamController<JobState> _controller =
      StreamController<JobState>.broadcast();
  Stream<JobState> get stream => _controller.stream;

  JobState _state = JobState(
    id: '',
    name: '',
    status: JobStatus.queued,
    stage: 'queued',
  );

  JobState get state => _state;

  bool _cancelled = false;
  Future<void> Function(JobProgress progress)? _work;

  void _emit(JobState s) {
    _state = s;
    if (!_controller.isClosed) _controller.add(s);
  }

  void _reset() {
    _cancelled = false;
    _emit(
      JobState(
        id: id,
        name: name,
        status: JobStatus.queued,
        stage: 'queued',
        progress: 0,
      ),
    );
  }

  Future<void> start(Future<void> Function(JobProgress progress) work) async {
    await cancel(); // ensure no concurrent run
    _work = work;
    _reset();
    _emit(_state.copyWith(status: JobStatus.running, stage: 'preparing'));

    final progress = JobProgress(
      report: (stage, p, [log]) {
        if (_controller.isClosed) return;
        _emit(
          JobState(
            id: id,
            name: name,
            status: JobStatus.running,
            stage: stage,
            progress: p,
          ),
        );
      },
      isCancelled: () => _cancelled,
    );

    try {
      await work(progress);
      if (_cancelled) {
        _emit(_state.copyWith(status: JobStatus.cancelled));
      } else {
        _emit(_state.copyWith(status: JobStatus.done, progress: 1));
      }
    } on JobCancelledException {
      _emit(_state.copyWith(status: JobStatus.cancelled));
    } catch (e) {
      _emit(
        _state.copyWith(
          status: JobStatus.error,
          error: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Future<void> retry() async {
    final work = _work;
    if (work != null) await start(work);
  }

  Future<void> cancel() async {
    _cancelled = true;
    if (_state.status == JobStatus.running ||
        _state.status == JobStatus.queued) {
      _emit(_state.copyWith(status: JobStatus.cancelled));
    }
  }

  Future<void> close() => _controller.close();
}
