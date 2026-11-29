import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';

/// Gemini native REST adapter (the Gemini GenerateContent API is **not**
/// OpenAI-compatible — key is a query parameter, responses differ).
class GeminiClient extends ProviderClient {
  GeminiClient({
    ApiClient? apiClient,
    String baseUrl = 'https://generativelanguage.googleapis.com',
  }) : _api = apiClient ?? ApiClient(),
       baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');

  final ApiClient _api;
  final String baseUrl;

  @override
  String get providerId => 'gemini';

  @override
  Future<ProviderTestResult> testConnection(
    String apiKey, {
    Map<String, String>? extraHeaders,
  }) async {
    try {
      final res = await _api.get('$baseUrl/v1beta/models?key=$apiKey');
      final body = ApiClient.expectJson(res, providerLabel: label);
      final models = body['models'];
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
      '$baseUrl/v1beta/models/${request.model}:generateContent?key=$apiKey',
      headers: {'Content-Type': 'application/json'},
      body: {
        'systemInstruction': {
          'parts': [
            {'text': request.systemPrompt},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': request.userMessage},
            ],
          },
        ],
        'generationConfig': {
          'maxOutputTokens': request.maxTokens,
          if (request.temperature != null) 'temperature': request.temperature,
        },
      },
    );
    final body = ApiClient.expectJson(res, providerLabel: label);
    final candidates = body['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final content = (candidates.first as Map<String, dynamic>)['content'];
      final parts = content is Map<String, dynamic> ? content['parts'] : null;
      if (parts is List) {
        final text = parts
            .map((p) => (p as Map<String, dynamic>)['text'])
            .join();
        if (text.trim().isNotEmpty) return ProviderChatResponse(text);
      }
    }
    throw Exception('$label returned no completion text.');
  }

  static String _safe(Object e) => e is Exception
      ? e.toString().replaceFirst('Exception: ', '')
      : e.toString();
}
