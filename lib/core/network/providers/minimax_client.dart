import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';

/// MiniMax native adapter.
///
/// MiniMax requires a group id (`MiniMax-Group-Id` header) alongside the Bearer
/// key. The group id is stored in the API keys vault next to the key and passed
/// through [extraHeaders]. MiniMax exposes **no OpenAI-compatible surface**:
/// endpoints and payloads follow `chatcompletion_v2`. Because MiniMax has no
/// public models list, "test connection" runs a 1-token probe; failures surface
/// honestly without ever claiming success.
class MiniMaxClient extends ProviderClient {
  MiniMaxClient({
    ApiClient? apiClient,
    String baseUrl = 'https://api.minimax.io',
  }) : _api = apiClient ?? ApiClient(),
       baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');

  final ApiClient _api;
  final String baseUrl;

  @override
  String get providerId => 'minimax';

  Map<String, String> _headers(
    String apiKey,
    Map<String, String>? extraHeaders,
  ) => {
    'Authorization': 'Bearer $apiKey',
    'Content-Type': 'application/json',
    if (extraHeaders != null) ...extraHeaders,
  };

  @override
  Future<ProviderTestResult> testConnection(
    String apiKey, {
    Map<String, String>? extraHeaders,
  }) async {
    try {
      // Probe with minimal output; authenticated requests return 200.
      final res = await _api.post(
        '$baseUrl/v1/text/chatcompletion_v2',
        headers: _headers(apiKey, extraHeaders),
        body: {
          'model': 'MiniMax-Text-01',
          'messages': [
            {'role': 'user', 'content': 'ping'},
          ],
          'max_tokens': 1,
        },
      );
      final body = ApiClient.expectJson(res, providerLabel: label);
      final baseResp = body['base_resp'];
      final statusCode = baseResp is Map<String, dynamic>
          ? baseResp['status_code']
          : null;
      if (statusCode == 0) {
        return ProviderTestResult.ok('Connected. (MiniMax reachable)');
      }
      return ProviderTestResult.fail(
        'MiniMax responded with status code $statusCode.',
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
      '$baseUrl/v1/text/chatcompletion_v2',
      headers: _headers(apiKey, extraHeaders),
      body: {
        'model': request.model,
        'messages': [
          {'role': 'system', 'content': request.systemPrompt},
          {'role': 'user', 'content': request.userMessage},
        ],
        'max_tokens': request.maxTokens,
        'temperature': request.temperature ?? 0.7,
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
