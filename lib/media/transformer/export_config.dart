import 'package:pocket_studio/media/transformer/media_engine_models.dart';

/// Validated configuration for a native export. Construct via
/// [ExportConfig.create] so invalid trims/dimensions fail before they reach the
/// platform bridge. Pure Dart (unit-tested).
class ExportConfig {
  const ExportConfig._({
    required this.inputUri,
    required this.outputPath,
    required this.startMs,
    required this.endMs,
    required this.width,
    required this.height,
    required this.fps,
    required this.videoBitrate,
    required this.audioBitrate,
  });

  final String inputUri;
  final String outputPath;
  final int startMs;
  final int endMs;
  final int width;
  final int height;
  final int fps;
  final int videoBitrate;
  final int audioBitrate;

  bool get hasTrim => startMs > 0 || endMs > 0;
  bool get hasTargetSize => width > 0 && height > 0;

  /// Validates and builds an [ExportConfig].
  ///
  /// Throws [MediaEngineException] (code [MediaEngineErrorCode.invalidUri] /
  /// [MediaEngineErrorCode.invalidConfig]) when the arguments are invalid.
  static ExportConfig create({
    required String inputUri,
    required String outputPath,
    int startMs = 0,
    int endMs = 0,
    int width = 0,
    int height = 0,
    int fps = 30,
    int videoBitrate = 0,
    int audioBitrate = 0,
  }) {
    final trimmed = inputUri.trim();
    if (trimmed.isEmpty || !_hasScheme(trimmed)) {
      throw const MediaEngineException(
        MediaEngineErrorCode.invalidUri,
        'inputUri must be an absolute path or a content:// URI.',
      );
    }
    if (outputPath.trim().isEmpty) {
      throw const MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'outputPath is required.',
      );
    }
    if (startMs < 0 || endMs < 0) {
      throw const MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'startMs and endMs must be >= 0.',
      );
    }
    if (endMs != 0 && endMs <= startMs) {
      throw MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'endMs ($endMs) must be greater than startMs ($startMs).',
      );
    }
    if (width < 0 || height < 0) {
      throw const MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'width and height must be >= 0.',
      );
    }
    if ((width == 0) != (height == 0)) {
      throw const MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'width and height must both be set or both be 0.',
      );
    }
    if (width > 0 && (width.isOdd || height.isOdd)) {
      throw MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'width and height must be even (got ${width}x$height).',
      );
    }
    if (fps <= 0 || fps > 120) {
      throw MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'fps must be in (0, 120] (got $fps).',
      );
    }
    if (videoBitrate < 0 || audioBitrate < 0) {
      throw const MediaEngineException(
        MediaEngineErrorCode.invalidConfig,
        'bitrates must be >= 0.',
      );
    }
    return ExportConfig._(
      inputUri: trimmed,
      outputPath: outputPath.trim(),
      startMs: startMs,
      endMs: endMs,
      width: width,
      height: height,
      fps: fps,
      videoBitrate: videoBitrate,
      audioBitrate: audioBitrate,
    );
  }

  /// Converts a bare filesystem path (e.g. from `file_picker`) to a `file://`
  /// URI so the native side treats it as a URI consistently.
  static String toUriInput(String raw) {
    if (_hasScheme(raw)) return raw;
    final normalized = raw.replaceAll(RegExp(r'\\'), '/');
    return _encodeFileUri(normalized);
  }

  static String _encodeFileUri(String path) {
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return path;
    final encoded = segments.map(Uri.encodeComponent).join('/');
    return 'file:///$encoded';
  }

  static bool _hasScheme(String raw) =>
      Uri.tryParse(raw)?.scheme.isNotEmpty ?? false;

  Map<String, dynamic> toBridgeMap() => {
    'inputUri': toUriInput(inputUri),
    'outputPath': outputPath,
    'startMs': startMs,
    'endMs': endMs,
    'width': width,
    'height': height,
    'fps': fps,
    'videoBitrate': videoBitrate,
    'audioBitrate': audioBitrate,
  };

  /// Privacy-aware reference to the input: the file name only. Persisted to
  /// render history instead of the full path.
  String get inputRef {
    final parsed = Uri.tryParse(inputUri);
    if (parsed != null && parsed.scheme == 'content') {
      final segments = parsed.pathSegments.where((s) => s.isNotEmpty);
      return segments.isEmpty ? 'content-uri' : segments.last;
    }
    final path = (parsed != null && parsed.path.isNotEmpty)
        ? parsed.path
        : inputUri;
    final parts = path.split('/').where((s) => s.isNotEmpty);
    return parts.isEmpty ? 'media' : parts.last;
  }
}