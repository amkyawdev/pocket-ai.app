/// Typed payloads shared between the Dart render layer and the native Android
/// media engine (Media3 Transformer) bridge.
///
/// These classes are pure Dart (no Flutter imports) so they can be unit-tested
/// and serialized deterministically. Field names here MUST match the native
/// side — see `docs/media_engine.md` for the channel schema.
library;

/// Stable error codes emitted by the native bridge or by local validation.
abstract final class MediaEngineErrorCode {
  static const invalidUri = 'invalid_uri';
  static const invalidConfig = 'invalid_config';
  static const noInput = 'no_input';
  static const exportInProgress = 'export_in_progress';
  static const noActiveJob = 'no_active_job';
  static const inputUnavailable = 'input_unavailable';
  static const unsupportedInput = 'unsupported_input';
  static const codecUnsupported = 'codec_unsupported';
  static const decodeFailed = 'decode_failed';
  static const encodeFailed = 'encode_failed';
  static const muxFailed = 'mux_failed';
  static const outputInvalid = 'output_invalid';
  static const exportFailed = 'export_failed';
  static const cancelled = 'cancelled';
  static const internal = 'internal';
}

/// Exception thrown by the media engine bridge.
class MediaEngineException implements Exception {
  const MediaEngineException(this.code, this.message);
  final String code;
  final String message;

  @override
  String toString() => 'MediaEngineException($code): $message';
}

/// Lifecycle of a native export job, mirrored from the Kotlin `Status` object.
enum MediaEngineJobStatus {
  running,
  done,
  error,
  cancelled,
  notFound;

  static MediaEngineJobStatus fromString(String? raw) => switch (raw) {
    'done' => done,
    'error' => error,
    'cancelled' => cancelled,
    'running' => running,
    _ => notFound,
  };
}

/// Snapshot of the H.264/AAC encoder situation on the device.
class CodecSnapshot {
  const CodecSnapshot({
    required this.mimeType,
    required this.available,
    required this.hardware,
    required this.software,
    required this.maxWidth,
    required this.maxHeight,
    required this.maxFps,
  });

  final String mimeType;
  final bool available;
  final bool hardware;
  final bool software;
  final int maxWidth;
  final int maxHeight;
  final int maxFps;

  factory CodecSnapshot.fromMap(String mimeType, Map<String, dynamic> m) =>
      CodecSnapshot(
        mimeType: mimeType,
        available: m['available'] == true,
        hardware: m['hardware'] == true,
        software: m['software'] == true,
        maxWidth: (m['maxWidth'] as num?)?.toInt() ?? -1,
        maxHeight: (m['maxHeight'] as num?)?.toInt() ?? -1,
        maxFps: (m['maxFps'] as num?)?.toInt() ?? -1,
      );
}

/// Device capability report from `getCapabilities`.
class MediaEngineCapabilities {
  const MediaEngineCapabilities({
    required this.platform,
    required this.media3Version,
    required this.deviceSdkInt,
    this.glesVersion = 'unknown',
    this.openglSupported = false,
    required this.videoEncoders,
    required this.videoDecoders,
    required this.audioEncoders,
    required this.audioDecoders,
    this.avc,
    this.aac,
    this.notes = const [],
  });

  final String platform;
  final String media3Version;
  final int deviceSdkInt;
  final String glesVersion;
  final bool openglSupported;
  final List<String> videoEncoders;
  final List<String> videoDecoders;
  final List<String> audioEncoders;
  final List<String> audioDecoders;
  final CodecSnapshot? avc;
  final CodecSnapshot? aac;
  final List<String> notes;

  bool get h264Supported => avc?.available ?? false;

  factory MediaEngineCapabilities.fromMap(Map<String, dynamic> m) {
    final codecs = m['codecs'] as Map<String, dynamic>? ?? const {};
    final avcMap = codecs['avc'];
    final aacMap = codecs['aac'];
    return MediaEngineCapabilities(
      platform: m['platform'] as String? ?? 'android',
      media3Version: m['media3Version'] as String? ?? 'unknown',
      deviceSdkInt: (m['deviceSdkInt'] as num?)?.toInt() ?? 0,
      glesVersion: m['glesVersion'] as String? ?? 'unknown',
      openglSupported: m['openglSupported'] == true,
      videoEncoders: _strList(codecs['videoEncoders']),
      videoDecoders: _strList(codecs['videoDecoders']),
      audioEncoders: _strList(codecs['audioEncoders']),
      audioDecoders: _strList(codecs['audioDecoders']),
      avc: avcMap is Map<String, dynamic>
          ? CodecSnapshot.fromMap('video/avc', avcMap)
          : null,
      aac: aacMap is Map<String, dynamic>
          ? CodecSnapshot.fromMap('audio/mp4a-latm', aacMap)
          : null,
      notes: _strList(m['notes']),
    );
  }

  static List<String> _strList(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];
}

/// One media track reported by `inspectMedia`.
class TrackInfo {
  const TrackInfo({
    required this.index,
    required this.mimeType,
    required this.trackType,
    this.codec,
  });

  final int index;
  final String mimeType;
  final String trackType;
  final String? codec;

  factory TrackInfo.fromMap(Map<String, dynamic> m) => TrackInfo(
    index: (m['index'] as num?)?.toInt() ?? 0,
    mimeType: m['mimeType'] as String? ?? '',
    trackType: m['trackType'] as String? ?? 'other',
    codec: m['codec'] as String?,
  );
}

/// Metadata returned by `inspectMedia`.
class MediaInfo {
  const MediaInfo({
    required this.uri,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.rotationDegrees,
    required this.container,
    required this.tracks,
    required this.hasVideo,
    required this.hasAudio,
    this.fileSizeBytes,
  });

  final String uri;
  final int durationMs;
  final int width;
  final int height;
  final int rotationDegrees;
  final String container;
  final List<TrackInfo> tracks;
  final bool hasVideo;
  final bool hasAudio;
  final int? fileSizeBytes;

  bool get probedOk => durationMs > 0 && width > 0 && height > 0;

  factory MediaInfo.fromMap(Map<String, dynamic> m) => MediaInfo(
    uri: m['uri'] as String? ?? '',
    durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
    width: (m['width'] as num?)?.toInt() ?? 0,
    height: (m['height'] as num?)?.toInt() ?? 0,
    rotationDegrees: (m['rotationDegrees'] as num?)?.toInt() ?? 0,
    container: m['container'] as String? ?? 'unknown',
    tracks: switch (m['tracks']) {
      final List raw => raw
          .whereType<Map>()
          .map((e) => TrackInfo.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      _ => const [],
    },
    hasVideo: m['hasVideo'] == true,
    hasAudio: m['hasAudio'] == true,
    fileSizeBytes: (m['fileSizeBytes'] as num?)?.toInt(),
  );
}

/// Output validation report produced by the native engine after export.
class OutputValidation {
  const OutputValidation({
    required this.ok,
    this.path,
    this.reason,
    this.sizeBytes,
    this.durationMs,
    this.width,
    this.height,
    this.videoMimeType,
    this.audioMimeType,
    this.encoder,
  });

  final bool ok;
  final String? path;
  final String? reason;
  final int? sizeBytes;
  final int? durationMs;
  final int? width;
  final int? height;
  final String? videoMimeType;
  final String? audioMimeType;
  final String? encoder;

  factory OutputValidation.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const OutputValidation(ok: false, reason: 'missing');
    return OutputValidation(
      ok: m['ok'] == true,
      path: m['path'] as String?,
      reason: m['reason'] as String?,
      sizeBytes: (m['sizeBytes'] as num?)?.toInt(),
      durationMs: (m['durationMs'] as num?)?.toInt(),
      width: (m['width'] as num?)?.toInt(),
      height: (m['height'] as num?)?.toInt(),
      videoMimeType: m['videoMimeType'] as String?,
      audioMimeType: m['audioMimeType'] as String?,
      encoder: m['encoder'] as String?,
    );
  }
}

/// Status snapshot of an export job (`getExportStatus` / event payload).
class MediaEngineJob {
  const MediaEngineJob({
    required this.jobId,
    required this.status,
    required this.progress,
    this.startedAtMs,
    this.finishedAtMs,
    this.outputPath,
    this.error,
    this.errorCode,
    this.validation,
  });

  final String jobId;
  final MediaEngineJobStatus status;
  final double progress; // 0..1
  final int? startedAtMs;
  final int? finishedAtMs;
  final String? outputPath;
  final String? error;
  final String? errorCode;
  final OutputValidation? validation;

  bool get isActive => status == MediaEngineJobStatus.running;

  factory MediaEngineJob.fromMap(Map<String, dynamic> m) => MediaEngineJob(
    jobId: m['jobId'] as String? ?? '',
    status: MediaEngineJobStatus.fromString(m['status'] as String?),
    progress: (m['progress'] as num?)?.toDouble() ?? 0,
    startedAtMs: (m['startedAtMs'] as num?)?.toInt(),
    finishedAtMs: (m['finishedAtMs'] as num?)?.toInt(),
    outputPath: m['outputPath'] as String?,
    error: m['error'] as String?,
    errorCode: m['errorCode'] as String?,
    validation: m['validation'] is Map<String, dynamic>
        ? OutputValidation.fromMap(m['validation'] as Map<String, dynamic>)
        : null,
  );

  Map<String, dynamic> toJson() => {
    'jobId': jobId,
    'status': status.name,
    'progress': progress,
    'startedAtMs': startedAtMs,
    'finishedAtMs': finishedAtMs,
    'outputPath': outputPath,
    'error': error,
    'errorCode': errorCode,
    'validation': validation == null
        ? null
        : {
            'ok': validation!.ok,
            'path': validation!.path,
            'reason': validation!.reason,
            'sizeBytes': validation!.sizeBytes,
            'durationMs': validation!.durationMs,
            'width': validation!.width,
            'height': validation!.height,
          },
  };
}