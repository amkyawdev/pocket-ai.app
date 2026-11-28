import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Experimental Android Media3 bridge for one local video and optional trim.
/// Does not implement resize, FPS, speed, effects, subtitles, or fallback.
/// It is not wired into the default render screen.
class ExperimentalMedia3Bridge {
  static const _methods = MethodChannel('pocket_studio/media3_export');
  static const _events = EventChannel('pocket_studio/media3_export/events');

  Stream<Map<String, dynamic>> get events {
    if (!Platform.isAndroid) {
      return Stream.error(UnsupportedError('Media3 is only available on Android.'));
    }
    return _events.receiveBroadcastStream().map(
      (event) => Map<String, dynamic>.from(event as Map),
    );
  }

  /// Wait for the native event listener to be attached before starting.
  Future<void> waitUntilReady() async {
    for (var i = 0; i < 40; i++) {
      if (await _methods.invokeMethod<bool>('ready') == true) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    throw StateError('Media3 event listener did not become ready.');
  }

  /// Subscribe to [events] before calling start. Output must not already exist.
  Future<void> start({
    required String input,
    required String output,
    int startMs = 0,
    int endMs = 0,
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Media3 is only available on Android.');
    }
    await _methods.invokeMethod<void>('start', {
      'input': input, 'output': output, 'startMs': startMs, 'endMs': endMs,
    });
  }

  Future<void> cancel() async {
    if (!Platform.isAndroid) return;
    await _methods.invokeMethod<void>('cancel');
  }
}
