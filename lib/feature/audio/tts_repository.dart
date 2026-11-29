import 'package:pocket_studio/core/common/security/secret_vault.dart';
import 'package:pocket_studio/core/database/json_file_store.dart';

/// Stores the ElevenLabs API key in the secure vault and the six Myanmar
/// voice-name → ElevenLabs voice-id mappings as plain JSON.
class TtsRepository {
  TtsRepository(this._vault, this._store);

  static const _keyVaultKey = 'tts:elevenlabs';
  static const _voicesCollection = 'tts_configs';
  static const _voicesId = 'elevenlabs';

  static const voiceNames = <String>[
    'Thiha',
    'Mya Mya',
    'Kyaw Kyaw',
    'Su Su',
    'Nandar',
    'Aung Aung',
  ];

  final SecretVault _vault;
  final JsonFileStore _store;

  Future<String?> key() => _vault.read(_keyVaultKey);
  Future<bool> hasKey() => _vault.contains(_keyVaultKey);
  Future<void> setKey(String key) => _vault.write(_keyVaultKey, key.trim());
  Future<void> removeKey() => _vault.delete(_keyVaultKey);

  Future<Map<String, String>> voices() async {
    final raw = await _store.read(_voicesCollection, _voicesId) ?? const {};
    return {
      for (final name in voiceNames) name: (raw[name] as String?) ?? '',
    };
  }

  Future<String> voiceIdFor(String name) async =>
      (await voices())[name] ?? '';

  Future<void> setVoice(String name, String id) async {
    final raw = await _store.read(_voicesCollection, _voicesId) ??
        <String, dynamic>{};
    raw[name] = id.trim();
    await _store.write(_voicesCollection, _voicesId, raw);
  }
}
