import 'dart:convert';

import 'package:crypto/crypto.dart';

/// PBKDF2 (HMAC-SHA256) password hashing for the **local demo** account store.
///
/// Never stores plaintext passwords. The `crypto` package is BoringSSL-backed
/// HMAC/SHA-256. A production backend would use a server-side verifier instead;
/// this exists so on-device demo accounts don't persist raw credentials.
class PasswordHasher {
  PasswordHasher._();

  static const _iterations = 60000;
  static const _keyLength = 32;

  static String hash(String password, String salt) {
    final derived = _pbkdf2(utf8.encode(password), utf8.encode(salt));
    return base64Encode(derived);
  }

  static bool verify(String password, String salt, String expectedHash) {
    final actual = hash(password, salt);
    // Constant-time comparison.
    return _constantEquals(utf8.encode(actual), utf8.encode(expectedHash));
  }

  static String newSalt() => base64Encode(
    List<int>.generate(16, (_) => DateTime.now().microsecondsSinceEpoch % 256),
  );

  static List<int> _pbkdf2(List<int> password, List<int> salt) {
    var u = Hmac(sha256, password).convert([...salt, 0, 0, 0, 1]).bytes;
    var result = List<int>.from(u);
    for (var i = 1; i < _iterations; i++) {
      u = Hmac(sha256, password).convert(u).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
    }
    return result.take(_keyLength).toList();
  }

  static bool _constantEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
