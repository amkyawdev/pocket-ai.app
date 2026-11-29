import 'dart:convert';
import 'dart:typed_data';

import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';

/// Raw audio returned by a TTS request.
class HfAudio {
  const HfAudio({required this.bytes, required this.mimeType});
  final Uint8List bytes;
  final String mimeType;
}

class HfInferenceResponse {
  const HfInferenceResponse({
    required this.status,
    required this.contentType,
    required this.bytes,
    this.json,
  });

  final int status;
  final String contentType;
  final Uint8List bytes;
  final Map<String, dynamic>? json;

  bool get isAudio => contentType.startsWith('audio/');
}

/// Generic transport for the Pocket Studio backend's `/api/hf/*` proxy.
///
/// The app never talks to Hugging Face directly and never holds a token — the
/// worker holds `HF_TOKEN` as a secret and forwards approved models. Adapters
/// (translation/TTS services) shape model-specific parameters; this only moves
/// bytes and maps errors.
abstract interface class HfInferenceTransport {
  bool get isConfigured;
  Future<HfBackendStatus> status();
  Future<HfInferenceResponse> infer({
    required String model,
    required Object inputs,
    Map<String, dynamic>? parameters,
    String accept,
  });
}

/// Default [HfInferenceTransport] implementation backed by [ApiClient].
class HfClient implements HfInferenceTransport {
  HfClient({
    required this.baseUrl,
    ApiClient? api,
    this.timeout = const Duration(seconds: 120),
  }) : _api = api ?? ApiClient(),
       _base = baseUrl.replaceAll(RegExp(r'/+$'), '');

  /// Backend base URL, read from `--dart-define=HF_BACKEND_URL=...`.
  static const configuredBackendUrl = String.fromEnvironment('HF_BACKEND_URL');

  final String baseUrl;
  final Duration timeout;
  final ApiClient _api;
  final String _base;

  @override
  bool get isConfigured => _base.isNotEmpty;

  String get _statusPath => '$_base/api/hf/status';
  String get _inferencePath => '$_base/api/hf/inference';

  @override
  Future<HfBackendStatus> status() async {
    final res = await _api.get(_statusPath, timeout: timeout);
    if (res.statusCode != 200) {
      throw HfErrorMapper.fromBackendResponse(status: res.statusCode, body: res.body);
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map) {
      throw const HfException(HfErrorKind.internal, 'Provider status is malformed.');
    }
    return HfBackendStatus.fromMap(Map<String, dynamic>.from(decoded));
  }

  /// Calls the worker proxy. On a 2xx returns the upstream body (audio bytes or
  /// parsed JSON); on non-2xx maps the backend error.
  @override
  Future<HfInferenceResponse> infer({
    required String model,
    required Object inputs,
    Map<String, dynamic>? parameters,
    String accept = 'application/json',
  }) async {
    final res = await _api.post(
      _inferencePath,
      headers: {'content-type': 'application/json', 'accept': accept},
      body: {'model': model, 'inputs': inputs, 'parameters': parameters},
      timeout: timeout,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HfErrorMapper.fromBackendResponse(
        status: res.statusCode,
        body: res.body,
        model: model,
      );
    }
    final ctype = res.headers['content-type'] ?? 'application/json';
    Map<String, dynamic>? json;
    if (!ctype.toLowerCase().startsWith('audio/')) {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map) json = Map<String, dynamic>.from(decoded);
    }
    return HfInferenceResponse(
      status: res.statusCode,
      contentType: ctype,
      bytes: res.bodyBytes,
      json: json,
    );
  }
}