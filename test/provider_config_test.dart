import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_studio/shared/models/provider_config.dart';

void main() {
  group('PsProviders', () {
    test('covers the five supported providers', () {
      expect(
        PsProviders.all,
        containsAll(['openai', 'gemini', 'anthropic', 'minimax', 'groq']),
      );
    });
    test('labels every provider', () {
      for (final id in PsProviders.all) {
        expect(PsProviders.label(id), isNotEmpty);
      }
    });
  });

  group('ProviderModels', () {
    test('every provider has at least one model', () {
      for (final id in PsProviders.all) {
        expect(
          ProviderModels.forProvider(id),
          isNotEmpty,
          reason: 'provider $id should ship at least one model',
        );
      }
    });
    test('unknown provider returns no models', () {
      expect(ProviderModels.forProvider('nope'), isEmpty);
      expect(ProviderModels.defaultModel('nope'), isEmpty);
    });
  });

  group('ProviderConfig serialization', () {
    test('round-trips a config via JSON without exposing the key value', () {
      final config = const ProviderConfig(
        id: 'openai',
        providerId: 'openai',
        model: 'gpt-4o-mini',
        hasKey: true,
        lastTestOk: true,
      );
      final map = config.toJson();
      expect(map.containsKey('key'), isFalse);
      expect(map['hasKey'], isTrue);

      final restored = ProviderConfig.fromJson(map);
      expect(restored.id, 'openai');
      expect(restored.model, 'gpt-4o-mini');
      expect(restored.hasKey, isTrue);
    });
  });
}
