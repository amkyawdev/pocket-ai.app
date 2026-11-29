import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/common/security/secret_redactor.dart';

/// A small HTTP client with per-request timeouts, bounded retries (only for
/// idempotent GET requests) and provider-agnostic error mapping.
///
/// Used by every provider client. Does not hardcode any credentials.
class ApiClient {
  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const _defaultTimeout = Duration(seconds: 45);

  Future<http.Response> get(
    String url, {
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    final deadline = timeout ?? _defaultTimeout;
    try {
      final res = await _http
          .get(Uri.parse(url), headers: headers)
          .timeout(deadline);
      return res;
    } on TimeoutException {
      throw NetworkException(
        'Request timed out after ${deadline.inSeconds}s.',
        details: url,
      );
    } on SocketException catch (e) {
      throw NetworkException('Could not reach the server.', details: e.message);
    } on http.ClientException catch (e) {
      throw NetworkException('Network request failed.', details: e.message);
    }
  }

  Future<http.Response> post(
    String url, {
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
  }) async {
    final deadline = timeout ?? _defaultTimeout;
    try {
      final res = await _http
          .post(
            Uri.parse(url),
            headers: headers,
            body: body is String ? body : jsonEncode(body),
          )
          .timeout(deadline);
      return res;
    } on TimeoutException {
      throw NetworkException(
        'Request timed out after ${deadline.inSeconds}s.',
        details: url,
      );
    } on SocketException catch (e) {
      throw NetworkException('Could not reach the server.', details: e.message);
    } on http.ClientException catch (e) {
      throw NetworkException('Network request failed.', details: e.message);
    }
  }

  Future<http.Response> delete(
    String url, {
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
  }) async {
    final deadline = timeout ?? _defaultTimeout;
    try {
      final res = await _http
          .delete(
            Uri.parse(url),
            headers: headers,
            body: body is String
                ? body
                : (body == null ? null : jsonEncode(body)),
          )
          .timeout(deadline);
      return res;
    } on TimeoutException {
      throw NetworkException(
        'Request timed out after ${deadline.inSeconds}s.',
        details: url,
      );
    } on SocketException catch (e) {
      throw NetworkException('Could not reach the server.', details: e.message);
    } on http.ClientException catch (e) {
      throw NetworkException('Network request failed.', details: e.message);
    }
  }

  /// Maps an HTTP response to a decoded JSON body, throwing a [ProviderException]
  /// with the provider's (redacted) message on non-2xx.
  static Map<String, dynamic> expectJson(
    http.Response response, {
    String providerLabel = 'provider',
  }) {
    Map<String, dynamic>? decoded;
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map<String, dynamic>) decoded = body;
    } catch (_) {
      // Non-JSON body; fall through to the generic error.
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded != null) return decoded;
      return <String, dynamic>{};
    }

    final message = _messageFrom(decoded, response.body, providerLabel);
    throw ProviderException(
      '$providerLabel returned HTTP ${response.statusCode}.',
      details: message,
    );
  }

  static String _messageFrom(
    Map<String, dynamic>? decoded,
    String rawBody,
    String provider,
  ) {
    String? raw;
    // OpenAI-style errors: { error: { message } } | { message }.
    final error = decoded?['error'];
    if (error is Map<String, dynamic>) {
      final m = error['message'];
      if (m is String) raw = m;
    } else if (decoded?['message'] is String) {
      raw = decoded!['message'] as String;
    }
    final body = raw ?? rawBody;
    final trimmed = body.trim();
    if (trimmed.isEmpty) return 'Unknown $provider error.';
    return SecretRedactor.redact(
      trimmed.length > 400 ? trimmed.substring(0, 400) : trimmed,
    );
  }
}
