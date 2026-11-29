import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';

/// Anthropic (Claude) native adapter — messages API, `x-api-key` +
/// `anthropic-version`; **not** OpenAI-compatible.
class AnthropicClient extends ProviderClient {
  AnthropicClient({
    ApiClient? apiClient,
    String baseUrl = 'https://api.anthropic.com',
  }) : _api = apiClient ?? ApiClient(),
       baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');

  final ApiClient _api;
  final String baseUrl;

  @override
  String get providerId => 'anthropic';

  Map<String, String> _headers(String apiKey) => {
    'x-api-key': apiKey,
    'anthropic-version': '2023-06-01',
    'content-type': 'application/json',
  };

  @override
  Future<ProviderTestResult> testConnection(
    String apiKey, {
    Map<String, String>? extraHeaders,
  }) async {
    try {
      final res = await _api.get(
        '$baseUrl/v1/models',
        headers: {'x-api-key': apiKey, 'anthropic-version': '2023-06-01'},
      );
      final body = ApiClient.expectJson(res, providerLabel: label);
      final models = body['data'];
      return ProviderTestResult.ok(
        'Connected (${models is List ? models.length : '?'} models available).',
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
      '$baseUrl/v1/messages',
      headers: _headers(apiKey),
      body: {
        'model': request.model,
        'system': request.systemPrompt,
        'messages': [
          {'role': 'user', 'content': request.userMessage},
        ],
        'max_tokens': request.maxTokens,
      },
    );
    final body = ApiClient.expectJson(res, providerLabel: label);
    final content = body['content'];
    if (content is List) {
      final text = content
          .whereType<Map<String, dynamic>>()
          .map((b) => b['text'])
          .where((t) => t is String)
          .join();
      if (text.trim().isNotEmpty) return ProviderChatResponse(text);
    }
    throw Exception('$label returned no completion text.');
  }

  static String _safe(Object e) => e is Exception
      ? e.toString().replaceFirst('Exception: ', '')
      : e.toString();
}
