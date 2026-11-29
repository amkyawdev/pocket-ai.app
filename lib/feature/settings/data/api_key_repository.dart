import 'package:pocket_studio/core/common/security/secret_vault.dart';
import 'package:pocket_studio/core/database/json_file_store.dart';
import 'package:pocket_studio/core/model/provider_config.dart';

/// Stores provider API keys in the secure vault and per-provider metadata
/// (model, last test status) as plain JSON. Keys themselves never leave the
/// vault and are never exposed to the UI beyond a `hasKey` flag.
class ApiKeyRepository {
  ApiKeyRepository(this._vault, this._store);

  static const _keyPrefix = 'apikey:';
  static const _metaCollection = 'provider_configs';

  final SecretVault _vault;
  final JsonFileStore _store;

  Future<List<ProviderConfig>> configs() async {
    final raws = await _store.list(_metaCollection);
    final byId = <String, ProviderConfig>{};
    for (final raw in raws) {
      final cfg = ProviderConfig.fromJson(raw);
      byId[cfg.id] = cfg;
    }
    final result = <ProviderConfig>[];
    for (final providerId in PsProviders.all) {
      final existing = byId[providerId];
      result.add(
        (existing ??
                ProviderConfig(
                  id: providerId,
                  providerId: providerId,
                  model: ProviderModels.defaultModel(providerId),
                ))
            .copyWith(hasKey: await _vault.contains(_keyPrefix + providerId)),
      );
    }
    return result;
  }

  Future<ProviderConfig> configFor(String providerId) async {
    final configs = await this.configs();
    return configs.firstWhere((c) => c.providerId == providerId);
  }

  Future<String?> keyFor(String providerId) =>
      _vault.read(_keyPrefix + providerId);

  Future<String?> _secretMeta(String providerId, String field) async {
    final raw = await _store.read(_metaCollection, providerId);
    if (raw == null) return null;
    final v = raw[field];
    return v is String ? v : null;
  }

  /// `MiniMax-Group-Id` required by MiniMax (stored alongside the key).
  Future<String?> groupIdFor(String providerId) =>
      _secretMeta(providerId, 'groupId');

  Future<void> setKey(
    String providerId,
    String apiKey, {
    String? model,
    String? groupId,
  }) async {
    await _vault.write(_keyPrefix + providerId, apiKey.trim());
    final raw =
        await _store.read(_metaCollection, providerId) ?? <String, dynamic>{};
    if (model != null) raw['model'] = model;
    if (groupId != null) raw['groupId'] = groupId;
    await _store.write(_metaCollection, providerId, raw);
  }

  Future<void> setModel(String providerId, String model) async {
    final raw =
        await _store.read(_metaCollection, providerId) ?? <String, dynamic>{};
    raw['model'] = model;
    await _store.write(_metaCollection, providerId, raw);
  }

  Future<void> recordTest(String providerId, bool ok, String message) async {
    final raw =
        await _store.read(_metaCollection, providerId) ?? <String, dynamic>{};
    raw['lastTest'] = DateTime.now().toIso8601String();
    raw['lastTestOk'] = ok;
    raw['lastTestMessage'] = message;
    await _store.write(_metaCollection, providerId, raw);
  }

  Future<void> removeKey(String providerId) async {
    await _vault.delete(_keyPrefix + providerId);
  }

  /// Use only for diagnostics/tests; never surface values.
  static String keyHint(String apiKey) {
    if (apiKey.isEmpty) return '';
    return apiKey.length <= 10
        ? '••••'
        : '${apiKey.substring(0, 4)}••••${apiKey.substring(apiKey.length - 4)}';
  }
}
