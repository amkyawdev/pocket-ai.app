import 'package:http/http.dart' as http;

import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';

/// Adapter for OpenAI-compatible `/chat/completions` endpoints.
///
/// Used for both **OpenAI** and **Groq** (Groq exposes an OpenAI-compatible
/// surface). Models and base URLs are distinct per provider.
class OpenAICompatibleClient extends ProviderClient {
  OpenAICompatibleClient({
    required this.providerId,
    required String baseUrl,
    ApiClient? apiClient,
    http.Client? httpClient,
  }) : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _api = apiClient ?? ApiClient(httpClient: httpClient);

  @override
  final String providerId;
  final String baseUrl;
  final ApiClient _api;

  Map<String, String> _headers(String apiKey) => {
    'Authorization': 'Bearer $apiKey',
    'Content-Type': 'application/json',
  };

  @override
  Future<ProviderTestResult> testConnection(
    String apiKey, {
    Map<String, String>? extraHeaders,
  }) async {
    try {
      final res = await _api.get(
        '$baseUrl/models',
        headers: {'Authorization': 'Bearer $apiKey'},
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = ApiClient.expectJson(res, providerLabel: label);
        final models = body['data'];
        return ProviderTestResult.ok(
          'Connected (${models is List ? models.length : '?'} models available).',
        );
      }
      final body = ApiClient.expectJson(res, providerLabel: label);
      return ProviderTestResult.fail(
        body['error']?['message']?.toString() ??
            'Connection test failed (HTTP ${res.statusCode}).',
      );
    } catch (e) {
      return ProviderTestResult.fail(_safe(e));
    }
  }

  @override
  Future<ProviderChatResponse> chat(
    String apiKey,
    ProviderChatRequest request, {
    Map<String, String>? extraHeaders,
  }) async {
    final res = await _api.post(
      '$baseUrl/chat/completions',
      headers: _headers(apiKey),
      body: {
        'model': request.model,
        'messages': [
          {'role': 'system', 'content': request.systemPrompt},
          {'role': 'user', 'content': request.userMessage},
        ],
        'max_tokens': request.maxTokens,
        if (request.temperature != null) 'temperature': request.temperature,
      },
    );
    final body = ApiClient.expectJson(res, providerLabel: label);
    final choices = body['choices'];
    if (choices is List && choices.isNotEmpty) {
      final message = (choices.first as Map<String, dynamic>)['message'];
      final content = message is Map<String, dynamic>
          ? message['content']
          : null;
      if (content is String && content.isNotEmpty) {
        return ProviderChatResponse(content);
      }
    }
    throw Exception('$label returned no completion text.');
  }

  static String _safe(Object e) => e is Exception
      ? e.toString().replaceFirst('Exception: ', '')
      : e.toString();
}
