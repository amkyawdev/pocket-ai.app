import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Thin wrapper over `flutter_secure_storage` (Android Keystore-backed,
/// iOS Keychain-backed) used for every secret: API keys, sessions and local
/// demo credentials.
///
/// Values are never printed, logged or exported. Only the presence/length of
/// a stored value is ever surfaced to the UI.
class SecretVault {
  SecretVault({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  final FlutterSecureStorage _storage;

  static const _prefix = 'ps_vault_';

  Future<void> write(String key, String value) =>
      _storage.write(key: _prefix + key, value: value);

  Future<String?> read(String key) => _storage.read(key: _prefix + key);

  Future<void> delete(String key) => _storage.delete(key: _prefix + key);

  Future<bool> contains(String key) async =>
      (await _storage.read(key: _prefix + key)) != null;

  /// All vault keys matching [prefix] (device-level, e.g. `apikey:`).
  Future<Set<String>> keysWithPrefix(String prefix) async {
    final all = await _storage.readAll();
    return all.keys
        .where((k) => k.startsWith(_prefix + prefix))
        .map((k) => k.substring(_prefix.length))
        .toSet();
  }

  Future<void> clear() => _storage.deleteAll();
}
