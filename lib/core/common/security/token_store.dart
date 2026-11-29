import 'package:pocket_studio/core/common/security/secret_vault.dart';

/// Where the Cloudflare session token is kept. Abstraction so unit tests can
/// use an in-memory store instead of the Keystore-backed vault.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Default token store backed by the secure vault.
class VaultTokenStore implements TokenStore {
  VaultTokenStore(this._vault, [this._key = 'cf_session']);

  final SecretVault _vault;
  final String _key;

  @override
  Future<String?> read() => _vault.read(_key);

  @override
  Future<void> write(String token) => _vault.write(_key, token);

  @override
  Future<void> clear() => _vault.delete(_key);
}

/// In-memory token store used by tests.
class MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}
