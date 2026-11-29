import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';

void main() {
  group('HfErrorMapper.fromBackendResponse', () {
    test('maps 429 to rateLimited', () {
      final e = HfErrorMapper.fromBackendResponse(
        status: 429,
        body: '{"error":"rate_limited","message":"no free quota"}',
      );
      expect(e.kind, HfErrorKind.rateLimited);
    });

    test('maps 503/error model_loading to modelLoading', () {
      final e = HfErrorMapper.fromBackendResponse(
        status: 503,
        body: '{"error":"model_loading","message":"still loading"}',
      );
      expect(e.kind, HfErrorKind.modelLoading);
    });

    test('maps upstream 401 to authFailed', () {
      final e = HfErrorMapper.fromBackendResponse(status: 401, body: '{"error":"auth_failed"}');
      expect(e.kind, HfErrorKind.authFailed);
    });

    test('maps provider 404 to modelUnavailable', () {
      final e = HfErrorMapper.fromBackendResponse(status: 404, body: '{"error":"model_unavailable"}');
      expect(e.kind, HfErrorKind.modelUnavailable);
    });

    test('maps 504 to timeout', () {
      expect(
        HfErrorMapper.fromBackendResponse(status: 504, body: '{}').kind,
        HfErrorKind.timeout,
      );
    });

    test('maps 413 to inputTooLarge', () {
      expect(
        HfErrorMapper.fromBackendResponse(status: 413, body: '{"error":"input_too_large"}').kind,
        HfErrorKind.inputTooLarge,
      );
    });

    test('maps hf_not_configured code', () {
      final e = HfErrorMapper.fromBackendResponse(
        status: 503,
        body: '{"error":"hf_not_configured","message":"no secret"}',
      );
      expect(e.kind, HfErrorKind.notConfigured);
    });
  });

  group('secret redaction', () {
    test('never leaks a pasted token through error messages', () {
      // A distinctive, long secret that must never surface verbatim.
      const token = 'abcDEFghijKLMNopqrstuvwxyz1234567890ABCDEF';
      final e = HfErrorMapper.fromBackendResponse(
        status: 401,
        body: '{"error":"auth_failed","message":"token $token rejected"}',
      );
      expect(e.message.contains(token), isFalse, reason: 'message: ${e.message}');
      expect(e.kind, HfErrorKind.authFailed);
    });

    test('redacts bearer headers in raw bodies', () {
      const raw =
          'unauthorized: Authorization: Bearer hf_productiontoken1234567890abcdef';
      final e = HfErrorMapper.fromBackendResponse(status: 401, body: raw);
      expect(e.message.contains('hf_productiontoken1234567890abcdef'), isFalse);
    });
  });

  group('HfException.retryable', () {
    test('transient kinds are retryable', () {
      expect(
        const HfException(HfErrorKind.rateLimited, 'x').retryable,
        isTrue,
      );
      expect(
        const HfException(HfErrorKind.modelLoading, 'x').retryable,
        isTrue,
      );
      expect(const HfException(HfErrorKind.timeout, 'x').retryable, isTrue);
    });

    test('permanent kinds are not retryable', () {
      expect(const HfException(HfErrorKind.authFailed, 'x').retryable, isFalse);
      expect(
        const HfException(HfErrorKind.invalidConfig, 'x').retryable,
        isFalse,
      );
      expect(const HfException(HfErrorKind.inputTooLarge, 'x').retryable, isFalse);
    });
  });
}