import 'package:pocket_studio/media/transformer/export_config.dart';
import 'package:pocket_studio/media/transformer/media_engine_models.dart';

/// Abstraction over the native media engine so controllers and tests can
/// substitute a fake implementation.
abstract interface class MediaEnginePlatformApi {
  bool get isSupported;

  Future<MediaEngineCapabilities> getCapabilities();

  Future<MediaInfo> inspectMedia(String uri);

  /// Starts an async export; returns the native job id.
  Future<String> startExport(ExportConfig config);

  Future<void> cancelExport(String jobId);

  Future<MediaEngineJob> getExportStatus(String jobId);

  /// Live job status updates (progress/completed/error/cancelled).
  Stream<MediaEngineJob> events();
}