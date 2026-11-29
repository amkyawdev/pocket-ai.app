import 'dart:typed_data';

import 'package:pocket_studio/core/network/hf/hf_client.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';

class FakeHfTransport implements HfInferenceTransport {
  FakeHfTransport({this.configured = true});

  bool configured;
  final calls = <Map<String, dynamic>>[];
  Object? throwError;

  /// Output queue for translation responses (text, in call order).
  final List<String> translations = [];

  /// Throw one transient [HfException] on the next N calls, then succeed.
  final transientFailuresQueue = <HfErrorKind>[];

  String audioMime = 'audio/mpeg';
  List<int> audioBytes = [1, 2, 3];

  @override
  bool get isConfigured => configured;

  @override
  Future<HfBackendStatus> status() async => HfBackendStatus(
    configured: configured,
    requireAuth: false,
    allowedModels: const [],
    note: '',
  );

  @override
  Future<HfInferenceResponse> infer({
    required String model,
    required Object inputs,
    Map<String, dynamic>? parameters,
    String accept = 'application/json',
  }) async {
    calls.add({
      'model': model,
      'inputs': inputs,
      'parameters': parameters,
      'accept': accept,
    });
    if (throwError != null) throw throwError!;
    if (transientFailuresQueue.isNotEmpty) {
      throw HfException(
        transientFailuresQueue.removeAt(0),
        'transient (retryable)',
      );
    }
    if (accept.contains('audio')) {
      return HfInferenceResponse(
        status: 200,
        contentType: audioMime,
        bytes: Uint8List.fromList(audioBytes),
        json: null,
      );
    }
    final text = translations.isEmpty ? '(empty)' : translations.removeAt(0);
    return HfInferenceResponse(
      status: 200,
      contentType: 'application/json',
      bytes: Uint8List(0),
      json: {'outputs': [{'translation_text': text}]},
    );
  }
}