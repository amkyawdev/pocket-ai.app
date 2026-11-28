import 'dart:convert';

/// Masks secret-looking strings in text that is shown in the UI or written to
/// logs, so a pasted API key can never leak back through error messages.
///
/// This is a best-effort heuristic (Bearer headers, `sk-…`, long mixed-case
/// base64-ish tokens). It is deliberately conservative: it never *uses* a
/// secret, it only hides it.
class SecretRedactor {
  SecretRedactor._();

  static final RegExp _bearer = RegExp(
    r'Bearer\s+(\S{6,})',
    caseSensitive: false,
  );
  static final RegExp _skPrefix = RegExp(
    r'((?:sk|sk-[A-Za-z0-9_]+|AIza|api[_-]?key)[-"=_ ]{0,4})([A-Za-z0-9_\-\.]{10,})',
    caseSensitive: false,
  );
  static final RegExp _longToken = RegExp(r'\b[A-Za-z0-9+/]{32,}={0,2}\b');

  static String redact(String text) {
    if (text.isEmpty) return text;
    var out = text;
    out = out.replaceAllMapped(_bearer, (m) => 'Bearer ${_mask(m.group(1)!)}');
    out = out.replaceAllMapped(
      _skPrefix,
      (m) => '${m.group(1)}${_mask(m.group(2)!)}',
    );
    out = out.replaceAllMapped(_longToken, (m) => _mask(m.group(0)!));
    return out;
  }

  static Map<String, dynamic> redactMap(Map<String, dynamic> map) {
    final copy = <String, dynamic>{};
    for (final entry in map.entries) {
      final key = entry.key;
      final value = entry.value;
      final lower = key.toLowerCase();
      if (value is String &&
          (lower.contains('key') ||
              lower.contains('token') ||
              lower.contains('secret'))) {
        copy[key] = '•••••';
      } else if (value is Map<String, dynamic>) {
        copy[key] = redactMap(value);
      } else if (value is List) {
        copy[key] = value
            .map((e) => e is Map<String, dynamic> ? redactMap(e) : e)
            .toList();
      } else {
        copy[key] = value;
      }
    }
    return copy;
  }

  static String _mask(String token) {
    if (token.length <= 8) return '••••••';
    return '${token.substring(0, 4)}••••${token.substring(token.length - 4)}';
  }

  /// Encodes a map to JSON with secrets already masked (for safe logging).
  static String safeJson(Object? data) {
    if (data == null) return 'null';
    if (data is Map<String, dynamic>) {
      return jsonEncode(redactMap(data));
    }
    return redact(jsonEncode(data));
  }
}
