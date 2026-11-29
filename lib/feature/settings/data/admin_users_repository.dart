import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/core/common/security/token_store.dart';

/// A single user row shown on the Admin page (read-only mirror of the worker's
/// D1 `users` table, minus credentials).
class AdminUser {
  const AdminUser({
    required this.email,
    required this.name,
    required this.status,
    required this.verified,
    this.createdAt,
    this.approvedAt,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    email: json['email'] as String? ?? '',
    name: json['name'] as String? ?? '',
    status: json['status'] as String? ?? 'pending',
    verified: (json['verified'] as num?)?.toInt() == 1,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.tryParse(json['created_at'] as String),
    approvedAt: json['approved_at'] == null
        ? null
        : DateTime.tryParse(json['approved_at'] as String),
  );

  final String email;
  final String name;
  final String status; // pending | approved | rejected
  final bool verified;
  final DateTime? createdAt;
  final DateTime? approvedAt;

  bool get isActive => status == 'approved';
}

/// Fetches the user list from the Cloudflare auth worker's `GET /api/users`
/// (admin-gated read-only endpoint).
class AdminUsersRepository {
  AdminUsersRepository({
    required String baseUrl,
    required TokenStore tokens,
    ApiClient? api,
  }) : _base = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _tokens = tokens,
       _api = api ?? ApiClient();

  final String _base;
  final TokenStore _tokens;
  final ApiClient _api;

  Future<List<AdminUser>> listUsers() async {
    // Authorization is enforced server-side; we only send the user's own
    // session token. No admin key is compiled into the app.
    final token = await _tokens.read();
    if (token == null) {
      throw ValidationException('Sign in with an admin account to view users.');
    }
    final res = await _api.get(
      '$_base/api/users',
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw ValidationException('Session expired. Please sign in again.');
    }
    if (res.statusCode == 403) {
      throw ValidationException('This account is not an admin.');
    }
    if (res.statusCode != 200) {
      throw AppException('Failed to load users (HTTP ${res.statusCode}).');
    }
    final body = _decode(res);
    final raw = body['users'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(AdminUser.fromJson)
        .toList(growable: false);
  }

  static Map<String, dynamic> _decode(http.Response res) {
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      return d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}