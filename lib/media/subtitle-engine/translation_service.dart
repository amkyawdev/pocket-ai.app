import 'dart:convert';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/feature/settings/data/api_key_repository.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';
import 'package:pocket_studio/core/model/provider_config.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';

/// Machine-translates subtitle cues via the user-configured provider.
///
/// Uses the same honest rules as recap generation: requires a real provider
/// key; failures surface as errors; never fabricates a translation. The batch
/// prompt asks the model for a compact JSON mapping cue index -> text.
class SubtitleTranslationService {
  SubtitleTranslationService({
    required ApiKeyRepository apiKeys,
    ProviderClient Function(String providerId)? clientFactory,
  }) : _apiKeys = apiKeys,
       _clientFactory = clientFactory ?? ProviderClient.forId;

  final ApiKeyRepository _apiKeys;
  final ProviderClient Function(String providerId) _clientFactory;

  Future<SubtitleDocument> translate(
    SubtitleDocument doc, {
    required String toLanguage,
  }) async {
    if (doc.cues.isEmpty) return doc;
    final config = await _recapModel();
    final key = await _apiKeys.keyFor(config.providerId);
    if (key == null) {
      throw NotConfiguredException(
        'No provider key configured for translation.',
      );
    }
    final client = _clientFactory(config.providerId);
    final groupId = await _apiKeys.groupIdFor(config.providerId);

    final sources = [
      for (final cue in doc.cues)
        '${cue.index}: ${cue.text.replaceAll('\n', ' / ')}',
    ].join('\n');

    final response = await client.chat(
      key,
      ProviderChatRequest(
        model: config.model,
        systemPrompt:
            'You translate subtitle text. Translate every cue into $toLanguage. '
            'Output ONLY a JSON object mapping the numeric cue index to the '
            'translated string. Keep line breaks as " | ". Return JSON only.',
        userMessage: 'Source cues:\n$sources',
        maxTokens: 2048,
        temperature: 0.3,
      ),
      extraHeaders: groupId != null && groupId.isNotEmpty
          ? {'MiniMax-Group-Id': groupId}
          : null,
    );

    final translations = _parseTranslations(response.text);
    return doc.copyWith(
      cues: [
        for (final cue in doc.cues)
          cue.copyWith(translation: translations[cue.index]),
      ],
    );
  }

  static Map<int, String> _parseTranslations(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'^```(?:json)?', multiLine: true), '')
        .replaceAll(RegExp(r'```$', multiLine: true), '')
        .trim();
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    Object? decoded;
    try {
      decoded = jsonDecode(
        start >= 0 && end > start ? cleaned.substring(start, end + 1) : cleaned,
      );
    } on FormatException {
      throw ProviderException(
        'Translation response could not be parsed. Please retry.',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ProviderException('Translation response was malformed.');
    }
    return {
      for (final entry in decoded.entries)
        if (int.tryParse('${entry.key}') != null)
          int.parse('${entry.key}'): (entry.value ?? '').toString(),
    };
  }

  Future<ProviderConfig> _recapModel() async {
    final configs = await _apiKeys.configs();
    for (final c in configs) {
      if (c.hasKey) return c;
    }
    throw NotConfiguredException(
      'No provider key is configured. Add one in "API Keys & Recap Model" to '
      'enable translation.',
    );
  }
}
