import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';

void main() {
  group('HfRetryPolicy', () {
    test('retries a transient failure then succeeds', () async {
      var attempts = 0;
      final result = await const HfRetryPolicy(
        maxAttempts: 4,
        baseDelay: Duration(milliseconds: 1),
      ).run<int>(() async {
        attempts++;
        if (attempts < 3) {
          throw const HfException(HfErrorKind.rateLimited, 'busy');
        }
        return 42;
      });
      expect(result, 42);
      expect(attempts, 3);
    });

    test('gives up after maxAttempts on a persistent transient error', () async {
      var attempts = 0;
      await expectLater(
        const HfRetryPolicy(
          maxAttempts: 3,
          baseDelay: Duration(milliseconds: 1),
        ).run<void>(() async {
          attempts++;
          throw const HfException(HfErrorKind.modelLoading, 'cold');
        }),
        throwsA(isA<HfException>()
            .having((e) => e.kind, 'kind', HfErrorKind.modelLoading)),
      );
      expect(attempts, 3);
    });

    test('does not retry a permanent error', () async {
      var attempts = 0;
      await expectLater(
        const HfRetryPolicy(
          maxAttempts: 5,
          baseDelay: Duration(milliseconds: 1),
        ).run<void>(() async {
          attempts++;
          throw const HfException(HfErrorKind.authFailed, 'denied');
        }),
        throwsA(isA<HfException>()),
      );
      expect(attempts, 1);
    });

    test('throws cancelled before starting when already cancelled', () async {
      var ran = false;
      await expectLater(
        const HfRetryPolicy().run<void>(
          () async => ran = true,
          isCancelled: () => true,
        ),
        throwsA(isA<HfException>()
            .having((e) => e.kind, 'kind', HfErrorKind.cancelled)),
      );
      expect(ran, isFalse);
    });

    test('respects a custom retryable predicate', () async {
      var attempts = 0;
      final result = await const HfRetryPolicy(
        maxAttempts: 3,
        baseDelay: Duration(milliseconds: 1),
      ).run<String>(
        () async {
          attempts++;
          if (attempts < 2) {
            throw const HfException(HfErrorKind.inputTooLarge, 'x');
          }
          return 'ok';
        },
        retryable: (kind) => kind == HfErrorKind.inputTooLarge,
      );
      expect(result, 'ok');
      expect(attempts, 2);
    });
  });
}