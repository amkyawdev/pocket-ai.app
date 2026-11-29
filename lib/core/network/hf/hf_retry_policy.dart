import 'dart:async';
import 'dart:math' as math;

import 'package:pocket_studio/core/network/hf/hf_errors.dart';

/// Retry/backoff policy for transient provider failures (429, 503 cold start,
/// timeouts, network). Never retries auth/config errors.
class HfRetryPolicy {
  const HfRetryPolicy({
    this.maxAttempts = 3,
    this.baseDelay = const Duration(milliseconds: 400),
    this.maxDelay = const Duration(seconds: 4),
    this.multiplier = 2.0,
  });

  final int maxAttempts;
  final Duration baseDelay;
  final Duration maxDelay;
  final double multiplier;

  /// Runs [action], retrying transient [HfException]s with exponential backoff.
  /// Rethrows the last error when attempts run out.
  Future<T> run<T>(
    Future<T> Function() action, {
    bool Function(HfErrorKind)? retryable,
    bool Function()? isCancelled,
  }) async {
    var attempt = 0;
    while (true) {
      if (isCancelled?.call() ?? false) {
        throw const HfException(HfErrorKind.cancelled, 'Cancelled by user.');
      }
      try {
        return await action();
      } catch (e) {
        final exception = HfErrorMapper.fromLocal(e);
        final retriable =
            retryable?.call(exception.kind) ?? exception.retryable;
        attempt++;
        if (!retriable || attempt >= maxAttempts) rethrow;
        final delayMs = math.min(
          maxDelay.inMilliseconds,
          baseDelay.inMilliseconds * math.pow(multiplier, attempt - 1).toInt(),
        );
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
  }
}