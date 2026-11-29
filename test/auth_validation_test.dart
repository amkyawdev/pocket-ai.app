import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_studio/core/common/security/password_hasher.dart';
import 'package:pocket_studio/core/common/utils/validators.dart';

void main() {
  group('email validation', () {
    test('accepts valid emails', () {
      expect(Validators.email('me@example.com').isValid, isTrue);
      expect(Validators.email('first.last+tag@sub.domain.co').isValid, isTrue);
    });

    test('rejects malformed emails', () {
      expect(Validators.email('not-an-email').isValid, isFalse);
      expect(Validators.email('a@b').isValid, isFalse);
      expect(Validators.email('').isValid, isFalse);
      expect(Validators.email('a b@c.com').isValid, isFalse);
    });
  });

  group('password validation', () {
    test('rejects short or empty passwords', () {
      expect(Validators.password('').isValid, isFalse);
      expect(Validators.password('7chars!').isValid, isFalse);
    });

    test('accepts 8+ char passwords', () {
      expect(Validators.password('longenough!').isValid, isTrue);
    });

    test('confirm password must match', () {
      expect(
        Validators.confirmPassword('abc12345', 'abc12345').isValid,
        isTrue,
      );
      expect(Validators.confirmPassword('abc12345', 'other').isValid, isFalse);
      expect(Validators.confirmPassword('', 'other').isValid, isFalse);
    });
  });

  group('source URL validation', () {
    test('accepts YouTube watch / shorts / youtu.be', () {
      expect(
        Validators.sourceUrl(
          'https://youtube.com/watch?v=abc123',
          isTiktok: false,
        ).isValid,
        isTrue,
      );
      expect(
        Validators.sourceUrl(
          'https://youtu.be/abc123',
          isTiktok: false,
        ).isValid,
        isTrue,
      );
      expect(
        Validators.sourceUrl(
          'https://www.youtube.com/shorts/abc',
          isTiktok: false,
        ).isValid,
        isTrue,
      );
    });

    test('rejects non-YouTube for youtube field', () {
      expect(
        Validators.sourceUrl('https://vimeo.com/123', isTiktok: false).isValid,
        isFalse,
      );
      expect(
        Validators.sourceUrl('not a url', isTiktok: false).isValid,
        isFalse,
      );
    });

    test('accepts TikTok URLs', () {
      expect(
        Validators.sourceUrl(
          'https://tiktok.com/@x/video/123',
          isTiktok: true,
        ).isValid,
        isTrue,
      );
      expect(
        Validators.sourceUrl(
          'https://vm.tiktok.com/abc',
          isTiktok: true,
        ).isValid,
        isTrue,
      );
    });
  });

  group('API key validation', () {
    test('rejects empty/spacey keys', () {
      expect(Validators.apiKey('').isValid, isFalse);
      expect(Validators.apiKey('with spacehere').isValid, isFalse);
      expect(Validators.apiKey('short').isValid, isFalse);
    });
    test('accepts plausible keys', () {
      expect(
        Validators.apiKey('sk-proj-abcdef123456789012345678901234').isValid,
        isTrue,
      );
      expect(
        Validators.apiKey('AIzaSyA-valid-and-long-enough-key').isValid,
        isTrue,
      );
    });
  });

  group('PasswordHasher', () {
    test('verifies a matching password', () {
      final salt = PasswordHasher.newSalt();
      final hash = PasswordHasher.hash('correct horse', salt);
      expect(PasswordHasher.verify('correct horse', salt, hash), isTrue);
      expect(PasswordHasher.verify('wrong', salt, hash), isFalse);
    });
    test('different salts produce different hashes', () {
      final h1 = PasswordHasher.hash('pw', PasswordHasher.newSalt());
      final h2 = PasswordHasher.hash('pw', PasswordHasher.newSalt());
      expect(h1, isNot(h2));
    });
  });
}
