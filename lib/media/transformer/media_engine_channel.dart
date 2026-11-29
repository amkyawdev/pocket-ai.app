import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:pocket_studio/media/transformer/export_config.dart';
import 'package:pocket_studio/media/transformer/media_engine_models.dart';
import 'package:pocket_studio/media/transformer/media_engine_platform_api.dart';

/// MethodChannel/EventChannel implementation of [MediaEnginePlatformApi].
///
/// Channel names ("pocket_studio/media_engine" and
/// "pocket_studio/media_engine/events") and payload schemas are stable and
/// documented in `docs/media_engine.md`. Every call normalizes a non-URI input
/// to a `file://` URI before it reaches the native side.
class MediaEngineChannel implements MediaEnginePlatformApi {
  static const String methodChannelName = 'pocket_studio/media_engine';
  static const String eventChannelName =
      'pocket_studio/media_engine/events';

  MediaEngineChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _method = methodChannel ?? const MethodChannel(methodChannelName),
       _event = eventChannel ?? const EventChannel(eventChannelName);

  final MethodChannel _method;
  final EventChannel _event;

  Stream<MediaEngineJob>? _events;

  @override
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<MediaEngineCapabilities> getCapabilities() async {
    final map = await _invokeMap('getCapabilities', null);
    return MediaEngineCapabilities.fromMap(map);
  }

  @override
  Future<MediaInfo> inspectMedia(String uri) async {
    final map = await _invokeMap('inspectMedia', {'uri': ExportConfig.toUriInput(uri)});
    return MediaInfo.fromMap(map);
  }

  @override
  Future<String> startExport(ExportConfig config) async {
    final map = await _invokeMap('startExport', config.toBridgeMap());
    final jobId = map['jobId'] as String?;
    if (jobId == null || jobId.isEmpty) {
      throw const MediaEngineException(
        MediaEngineErrorCode.internal,
        'Native engine did not return a job id.',
      );
    }
    return jobId;
  }

  @override
  Future<void> cancelExport(String jobId) async {
    await _method.invokeMethod<void>('cancelExport', {'jobId': jobId});
  }

  @override
  Future<MediaEngineJob> getExportStatus(String jobId) async {
    final map = await _invokeMap('getExportStatus', {'jobId': jobId});
    return MediaEngineJob.fromMap(map);
  }

  @override
  Stream<MediaEngineJob> events() {
    return _events ??= _event
        .receiveBroadcastStream()
        .map((raw) {
          final map = raw is Map<Object?, Object?>
              ? Map<String, dynamic>.from(raw)
              : <String, dynamic>{};
          return MediaEngineJob.fromMap(map);
        });
  }

  Future<Map<String, dynamic>> _invokeMap(
    String method,
    Map<String, Object?>? arguments,
  ) async {
    final result = await _method.invokeMethod<Object?>(method, arguments);
    if (result is! Map) {
      throw const MediaEngineException(
        MediaEngineErrorCode.internal,
        'Unexpected response from native engine.',
      );
    }
    return Map<String, dynamic>.from(result);
  }
}