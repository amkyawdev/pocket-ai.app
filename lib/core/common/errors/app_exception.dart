/// A typed exception with a user-facing message and an optional machine code.
///
/// All feature layers throw [AppException] (or a subclass) so the UI can
/// display a safe, non-secret message. Raw HTTP/parse errors are wrapped.
class AppException implements Exception {
  AppException(this.message, {this.code, this.details});

  final String message;

  /// Stable machine code, e.g. `auth_invalid_credentials`, `network_timeout`.
  /// Never carries sensitive data.
  final String? code;

  /// Optional developer-facing detail. Must be safe to log (already redacted).
  final Object? details;

  @override
  String toString() =>
      'AppException($code): $message${details == null ? '' : ' — $details'}';
}

/// Raised when the user is not authenticated.
class NotAuthenticatedException extends AppException {
  NotAuthenticatedException()
    : super(
        'You need to be signed in to continue.',
        code: 'auth_not_authenticated',
      );
}

/// Raised for network / transport failures (timeouts, refused connections).
class NetworkException extends AppException {
  NetworkException(String message, {Object? details})
    : super(message, code: 'network_error', details: details);
}

/// Raised for partner/LLM API errors (provider-specific status handling).
class ProviderException extends AppException {
  ProviderException(String message, {Object? details})
    : super(message, code: 'provider_error', details: details);
}

/// Raised when a requested feature is not configured (e.g. no API key set).
class NotConfiguredException extends AppException {
  NotConfiguredException(String message, {String? code})
    : super(message, code: code ?? 'not_configured');
}

/// Raised when validation fails.
class ValidationException extends AppException {
  ValidationException(String message) : super(message, code: 'validation');
}
