import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/model/provider_config.dart';

import 'package:pocket_studio/core/network/providers/anthropic_client.dart';
import 'package:pocket_studio/core/network/providers/gemini_client.dart';
import 'package:pocket_studio/core/network/providers/minimax_client.dart';
import 'package:pocket_studio/core/network/providers/openai_compatible_client.dart';

/// Result of a connection test against a provider.
class ProviderTestResult {
  ProviderTestResult._(this.ok, this.message, this.at);
  ProviderTestResult.ok(String message) : this._(true, message, DateTime.now());
  ProviderTestResult.fail(String message)
    : this._(false, message, DateTime.now());

  final bool ok;
  final String message;
  final DateTime at;
}

/// A chat completion request to a provider.
class ProviderChatRequest {
  const ProviderChatRequest({
    required this.model,
    required this.systemPrompt,
    required this.userMessage,
    this.maxTokens = 1024,
    this.temperature,
  });

  final String model;
  final String systemPrompt;
  final String userMessage;
  final int maxTokens;
  final double? temperature;
}

/// A chat completion response.
class ProviderChatResponse {
  const ProviderChatResponse(this.text);
  final String text;
}

/// Provider-specific adapter. Providers are **not** all OpenAI-compatible, so
/// each adapter implements its own wire format and auth scheme.
abstract class ProviderClient {
  String get providerId;

  String get label => PsProviders.label(providerId);

  /// Verifies [apiKey] with the provider (models list / minimal auth probe).
  /// Providers that need extra secret context (e.g. MiniMax group id) accept
  /// it through [extraHeaders].
  Future<ProviderTestResult> testConnection(
    String apiKey, {
    Map<String, String>? extraHeaders,
  });

  /// Sends a chat completion request. Throws [ProviderException] /
  /// [NotConfiguredException] on failure — the UI never fabricates success.
  Future<ProviderChatResponse> chat(
    String apiKey,
    ProviderChatRequest request, {
    Map<String, String>? extraHeaders,
  });

  /// Instantiates the adapter for a provider id.
  static ProviderClient forId(String providerId) {
    switch (providerId) {
      case PsProviders.openai:
        return OpenAICompatibleClient(
          baseUrl: 'https://api.openai.com/v1',
          providerId: PsProviders.openai,
        );
      case PsProviders.groq:
        return OpenAICompatibleClient(
          baseUrl: 'https://api.groq.com/openai/v1',
          providerId: PsProviders.groq,
        );
      case PsProviders.gemini:
        return GeminiClient();
      case PsProviders.anthropic:
        return AnthropicClient();
      case PsProviders.minimax:
        return MiniMaxClient();
      default:
        throw NotConfiguredException('Unknown provider "$providerId".');
    }
  }
}
