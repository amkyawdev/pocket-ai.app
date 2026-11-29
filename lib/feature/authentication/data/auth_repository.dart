import 'dart:convert';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/common/security/password_hasher.dart';
import 'package:pocket_studio/core/common/security/secret_vault.dart';
import 'package:pocket_studio/core/model/user.dart';

/// Authentication abstraction.
///
/// The default build ships [LocalDemoAuthRepository], a clearly-labelled
/// on-device implementation: accounts persist in the secure vault and no
/// network call happens. To go to production, implement this interface against
/// your backend (e.g. Supabase Auth, Firebase Auth, a custom API) — the app UI
/// and routing never change. **Never** pretend a remote call succeeded when it
/// did not; demo flows are labelled as demo in the UI.
abstract class AuthRepository {
  Future<PsUser?> currentUser();

  Future<PsUser> register({
    required String email,
    required String password,
    String? displayName,
  });

  Future<PsUser> login({required String email, required String password});

  Future<void> logout();

  /// Sends a password reset email. In demo builds no email can actually be
  /// sent; the UI surfaces that instead of faking delivery.
  Future<void> sendPasswordReset({required String email});

  /// Marks an email as verified (demo). A real backend verifies on click of an
  /// emailed link; this on-device step is explicitly labelled as demo.
  Future<PsUser> markEmailVerified(PsUser user);

  /// Deletes the account (and its local data). Demo: removes on-device account.
  Future<void> deleteAccount(PsUser user);
}

/// On-device demo implementation. Accounts are PBKDF2-hashed and stored in the
/// secure vault. Clearly demo: there is no server, so there is no real
/// verification email or cross-device sync.
class LocalDemoAuthRepository implements AuthRepository {
  LocalDemoAuthRepository(this._vault);

  final SecretVault _vault;

  static const _accountPrefix = 'account:';

  @override
  Future<PsUser?> currentUser() async {
    final keys = await _vault.keysWithPrefix(_accountPrefix);
    for (final key in keys) {
      final raw = await _vault.read(_vaultKey(key));
      if (raw == null) continue;
      final map = _decode(raw);
      if (map?['session'] == true && map?['user'] != null) {
        return PsUser.fromJson(map!['user']);
      }
    }
    // Single-user device: restore the only account you have, unless it was
    // explicitly logged out (session == false).
    for (final key in keys) {
      final raw = await _vault.read(_vaultKey(key));
      if (raw == null) continue;
      final map = _decode(raw);
      if (map?['user'] != null && map?['session'] != false) {
        return PsUser.fromJson(map!['user']);
      }
    }
    return null;
  }

  Map<String, dynamic>? _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _find(String email) async {
    final keys = await _vault.keysWithPrefix(_accountPrefix);
    for (final key in keys) {
      final raw = await _vault.read(_vaultKey(key));
      if (raw == null) continue;
      final map = _decode(raw);
      final user = map?['user'];
      if (user is Map<String, dynamic> &&
          user['email']?.toString().toLowerCase() == email.toLowerCase()) {
        return map;
      }
    }
    return null;
  }

  String _idFor(String email) => 'u_${email.hashCode.abs().toRadixString(16)}';

  String _vaultKey(String id) => '$_accountPrefix$id';

  Future<void> _persist(
    PsUser user, {
    required bool session,
    String? salt,
    String? hash,
  }) async {
    final existing = await _find(user.email);
    final raw = jsonEncode({
      'salt': salt ?? existing?['salt'],
      'hash': hash ?? existing?['hash'],
      'user': user.toJson(),
      'session': session,
    });
    await _vault.write(_vaultKey(user.id), raw);
  }

  @override
  Future<PsUser> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (await _find(normalized) != null) {
      throw ValidationException(
        'ဒီအီးမေးလ်နဲ့ အကောင့်ရှိပြီးဖြစ်ပါသည်။ Login ဝင်ပါ။',
      );
    }
    final user = PsUser(
      id: _idFor(normalized),
      email: normalized,
      displayName: displayName?.trim(),
      emailVerified: false,
      createdAt: DateTime.now(),
      authProvider: 'local_email',
    );
    final salt = PasswordHasher.newSalt();
    final hash = PasswordHasher.hash(password, salt);
    await _persist(user, session: true, salt: salt, hash: hash);
    return user;
  }

  @override
  Future<PsUser> login({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final existing = await _find(normalized);
    if (existing == null) {
      throw ValidationException(
        'ဒီအီးမေးလ်အတွက် အကောင့်မရှိပါ။ အရင် Register လုပ်ပါ။',
      );
    }
    final salt = existing['salt'] as String? ?? '';
    final hash = existing['hash'] as String? ?? '';
    if (!PasswordHasher.verify(password, salt, hash)) {
      throw ValidationException('အီးမေးလ် သို့မဟုတ် စကားဝှက် မှားနေပါသည်။');
    }
    final user = PsUser.fromJson(existing['user'] as Map<String, dynamic>);
    await _persist(user, session: true, salt: salt, hash: hash);
    return user;
  }

  @override
  Future<void> logout() async {
    final user = await currentUser();
    if (user != null) {
      final existing = await _find(user.email);
      await _persist(
        user,
        session: false,
        salt: existing?['salt'] as String?,
        hash: existing?['hash'] as String?,
      );
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    // Demo: no email server. Nothing (and no leak) to do — the UI shows
    // guidance instead of faking a "sent" notification.
  }

  @override
  Future<PsUser> markEmailVerified(PsUser user) async {
    final verified = user.copyWith(emailVerified: true);
    final existing = await _find(user.email);
    await _persist(
      verified,
      session: true,
      salt: existing?['salt'] as String?,
      hash: existing?['hash'] as String?,
    );
    return verified;
  }

  @override
  Future<void> deleteAccount(PsUser user) async {
    await _vault.delete(_vaultKey(user.id));
  }
}
