import 'dart:convert';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/datastore/settings_store.dart';
import 'package:pocket_studio/feature/settings/data/api_key_repository.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';
import 'package:pocket_studio/core/model/provider_config.dart';
import 'package:pocket_studio/core/model/recap_script.dart';
import 'package:pocket_studio/domain/usecases/source_validator.dart';

/// Orchestrates "Generate Recap": transcript -> recap script via the chosen
/// configured provider.
///
/// Honesty rules:
/// * No provider key  -> [NotConfiguredException] (UI explains, never pretends).
/// * URL retrieval is unavailable in this build ([RecapSourceValidator
///   .isUrlRetrievalAvailable] is false) — the UI explains this and offers
///   upload/paste instead.
/// * [generateDemo] produces a clearly-labelled sample script so the MVP flow
///   is usable without a remote LLM.
class RecapService {
  RecapService({
    required ApiKeyRepository apiKeys,
    required SettingsStore settings,
    ProviderClient Function(String providerId)? clientFactory,
  }) : _apiKeys = apiKeys,
       _settings = settings,
       _clientFactory = clientFactory ?? ProviderClient.forId;

  final ApiKeyRepository _apiKeys;
  final SettingsStore _settings;
  final ProviderClient Function(String providerId) _clientFactory;

  Future<ProviderConfig> recapModel() async {
    final configs = await _apiKeys.configs();
    // Prefer a provider that has a key set.
    for (final c in configs) {
      if (c.hasKey) return c;
    }
    throw NotConfiguredException(
      'No recap model is configured. Open "API Keys & Recap Model" and add a '
      'provider key (Gemini, Claude, MiniMax, OpenAI or Groq).',
    );
  }

  /// Runs real generation through the configured provider.
  Future<RecapScript> generate({
    required String title,
    required String language,
    required RecapSource source,
  }) async {
    final transcript = source.transcript?.trim();
    if (transcript == null || transcript.isEmpty) {
      throw ValidationException(
        'No transcript to recap. URL retrieval is not enabled in this build — '
        'please upload a file or paste the transcript text.',
      );
    }
    if (source.type == RecapSourceType.youtube ||
        source.type == RecapSourceType.tiktok) {
      if (!RecapSourceValidator.isUrlRetrievalAvailable(source)) {
        throw ValidationException(
          'Automatic URL retrieval is unavailable in this build (it needs a '
          'backend + transcription service and must respect each platform\'s '
          'terms). Upload the file or paste the transcript instead.',
        );
      }
    }

    final config = await recapModel();
    final key = await _apiKeys.keyFor(config.providerId);
    if (key == null) {
      throw NotConfiguredException(
        '${config.label} has no key saved. Add it in API Keys & Recap Model.',
      );
    }

    final client = _clientFactory(config.providerId);
    final groupId = await _apiKeys.groupIdFor(config.providerId);
    final systemPrompt = _settings.autoSystemPrompt
        ? (_settings.systemPromptCustom)
        : '';
    final skill = _settings.recapSkillScript;

    final response = await client.chat(
      key,
      ProviderChatRequest(
        model: config.model,
        systemPrompt: [
          if (systemPrompt.isNotEmpty) systemPrompt,
          'Use the recap skill script below as the workflow you follow:',
          skill,
          ('Output ONLY a JSON array of scenes with fields: '
              '"title" (string), "visuals" (shot/motion direction), '
              '"narration" (voiceover line), "subtitle" (short caption). '
              'Return JSON only — no markdown fences.'),
        ].join('\n'),
        userMessage:
            'Language: $language\nTranscript:\n${_truncate(transcript)}',
        maxTokens: 2048,
        temperature: 0.6,
      ),
      extraHeaders: groupId != null && groupId.isNotEmpty
          ? {'MiniMax-Group-Id': groupId}
          : null,
    );

    return RecapScript(
      id: 's_${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}',
      title: title,
      language: language,
      scenes: _parseScenes(response.text),
      modelId: '${config.providerId}:${config.model}',
      generatedAt: DateTime.now(),
    );
  }

  /// Demo generation — a clearly labelled sample, no network call.
  Future<RecapScript> generateDemo({
    required String title,
    required String language,
    required RecapSource source,
  }) async {
    final transcript =
        source.transcript?.trim() ??
        'Demo transcript placeholder: use upload or paste to provide your own.';
    final words = transcript.split(RegExp(r'\s+'));
    final scenes = <RecapScene>[];
    const chunkWords = 28;
    var offset = 0;
    var start = 0;
    while (offset < words.length) {
      final take = words.skip(offset).take(chunkWords).join(' ');
      if (take.isEmpty) break;
      final i = scenes.length + 1;
      scenes.add(
        RecapScene(
          index: i,
          title: 'Demo scene $i',
          visuals: 'slow push-in on footage • $language',
          narration: 'Demo narration line $i.',
          subtitle: take.length > 48 ? take.substring(0, 48) : take,
          startMs: start,
          durationMs: 3200,
        ),
      );
      start += 3200;
      offset += chunkWords;
    }
    if (scenes.isEmpty) {
      scenes.add(
        const RecapScene(
          index: 1,
          title: 'Demo scene',
          visuals: 'placeholder motion',
          narration: 'Demo narration line.',
          subtitle: 'Pocket Studio demo recap',
          startMs: 0,
          durationMs: 3200,
        ),
      );
    }
    return RecapScript(
      id: 'demo_${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}',
      title: title,
      language: language,
      scenes: scenes,
      modelId: 'demo',
      generatedAt: DateTime.now(),
    );
  }

  static List<RecapScene> _parseScenes(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'^```(?:json)?', multiLine: true), '')
        .replaceAll(RegExp(r'```$', multiLine: true), '')
        .trim();
    final start = cleaned.indexOf('[');
    final end = cleaned.lastIndexOf(']');
    final jsonText = start >= 0 && end > start
        ? cleaned.substring(start, end + 1)
        : cleaned;

    Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException {
      throw ProviderException(
        'The model returned content that could not be parsed as a scene plan.',
      );
    }
    if (decoded is! List) {
      throw ProviderException('Expected a JSON array of scenes.');
    }
    final scenes = <RecapScene>[];
    for (var i = 0; i < decoded.length; i++) {
      final item = decoded[i];
      if (item is! Map<String, dynamic>) continue;
      final startMs = scenes.isEmpty
          ? 0
          : scenes.last.startMs + scenes.last.durationMs;
      scenes.add(
        RecapScene(
          index: i + 1,
          title: '${item['title'] ?? 'Scene ${i + 1}'}',
          visuals: '${item['visuals'] ?? ''}',
          narration: '${item['narration'] ?? ''}',
          subtitle: '${item['subtitle'] ?? ''}',
          startMs: startMs,
          durationMs: 3200,
        ),
      );
    }
    if (scenes.isEmpty) {
      throw ProviderException('The model returned an empty scene list.');
    }
    return scenes;
  }

  static String _truncate(String text, {int max = 12000}) =>
      text.length <= max ? text : text.substring(0, max);
}
