import 'dart:convert';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/common/security/secret_redactor.dart';

/// Stable error categories surfaced to the UI. Mirror of the worker's `error`
/// codes plus local categories.
enum HfErrorKind {
  notConfigured,
  unauthorized,
  invalidConfig,
  modelUnavailable,
  modelNotAllowed,
  modelLoading,
  rateLimited,
  authFailed,
  timeout,
  inputTooLarge,
  upstreamRejected,
  upstreamError,
  network,
  cancelled,
  internal,
}

class HfException implements Exception {
  const HfException(this.kind, this.message);
  final HfErrorKind kind;
  final String message;

  bool get retryable => switch (kind) {
    HfErrorKind.rateLimited ||
    HfErrorKind.modelLoading ||
    HfErrorKind.timeout ||
    HfErrorKind.upstreamError ||
    HfErrorKind.network => true,
    _ => false,
  };

  @override
  String toString() => 'HfException(${kind.name}): $message';
}

/// Maps backend/HTTP outcomes to [HfException] while redacting anything that
/// could look like a secret (the server token or pasted tokens) before it
/// reaches logs/UI.
abstract final class HfErrorMapper {
  static HfException fromBackendResponse({
    required int status,
    required String body,
    String? model,
  }) {
    final redacted = SecretRedactor.redact(body);
    String? code;
    String? message;
    try {
      final decoded = jsonDecode(redacted);
      if (decoded is Map) {
        code = (decoded['error'] as String?) ?? (decoded['code'] as String?);
        message = decoded['message'] as String?;
      }
    } catch (_) {
      // Non-JSON body: fall back to the raw (redacted) text.
    }

    final detail = message ?? redacted.trim();
    final kind = _kindFrom(status, code, detail);
    return HfException(
      kind,
      _friendly(kind, detail, model),
    );
  }

  static HfException fromLocal(Object e) {
    if (e is HfException) return e;
    if (e is NetworkException) {
      return HfException(
        HfErrorKind.network,
        'Could not reach the provider backend: ${SecretRedactor.redact(e.message)}',
      );
    }
    if (e is AppException) {
      return HfException(HfErrorKind.internal, SecretRedactor.redact(e.message));
    }
    return HfException(
      HfErrorKind.internal,
      'Unexpected provider error: ${SecretRedactor.redact(e.toString())}',
    );
  }

  static HfErrorKind _kindFrom(int status, String? code, String detail) {
    switch (code) {
      case 'hf_not_configured':
        return HfErrorKind.notConfigured;
      case 'unauthorized':
        return HfErrorKind.unauthorized;
      case 'model_not_allowed':
        return HfErrorKind.modelNotAllowed;
      case 'model_unavailable':
        return HfErrorKind.modelUnavailable;
      case 'model_loading':
        return HfErrorKind.modelLoading;
      case 'rate_limited':
        return HfErrorKind.rateLimited;
      case 'auth_failed':
        return HfErrorKind.authFailed;
      case 'timeout':
        return HfErrorKind.timeout;
      case 'input_too_large':
        return HfErrorKind.inputTooLarge;
      case 'upstream_rejected':
        return HfErrorKind.upstreamRejected;
      case 'upstream_error':
        return HfErrorKind.upstreamError;
      default:
        break;
    }
    return switch (status) {
      401 => HfErrorKind.authFailed,
      403 => HfErrorKind.unauthorized,
      404 => HfErrorKind.modelUnavailable,
      408 || 504 => HfErrorKind.timeout,
      429 => HfErrorKind.rateLimited,
      503 => HfErrorKind.modelLoading,
      413 => HfErrorKind.inputTooLarge,
      _ => HfErrorKind.upstreamRejected,
    };
  }

  static String _friendly(HfErrorKind kind, String detail, String? model) {
    final subject = model == null ? '' : ' ($model)';
    return switch (kind) {
      HfErrorKind.notConfigured =>
        'The provider backend has no Hugging Face secret configured yet.', //
      HfErrorKind.unauthorized =>
        'Sign in first, or the backend requires authorization.$subject', //
      HfErrorKind.modelNotAllowed =>
        'The backend does not allow that model.$subject', //
      HfErrorKind.modelUnavailable =>
        'That model is not available on the provider.$subject', //
      HfErrorKind.modelLoading =>
        'That model is still loading (cold start). Retry shortly.$subject', //
      HfErrorKind.rateLimited =>
        'Rate limited or no free quota (429). HF free access/credits depend '
            'on the account and model, and can change.', //
      HfErrorKind.authFailed =>
        'Hugging Face rejected the server token.$subject', //
      HfErrorKind.timeout => 'The request timed out.$subject', //
      HfErrorKind.inputTooLarge => 'The input is too large for this model.$subject', //
      HfErrorKind.upstreamRejected => detail.isEmpty ? 'Provider rejected the request.' : detail,
      HfErrorKind.upstreamError =>
        'The provider failed upstream${detail.isEmpty ? '' : ': $detail'}$subject', //
      HfErrorKind.network => 'Network error while contacting the provider backend.', //
      HfErrorKind.cancelled => 'Cancelled.', //
      HfErrorKind.internal => 'An unexpected provider error occurred.', //
      HfErrorKind.invalidConfig => 'Invalid request configuration:$subject',
    };
  }
}