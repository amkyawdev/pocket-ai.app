import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/errors/app_exception.dart';
import '../../core/network/api_client.dart';
import '../../core/security/token_store.dart';
import '../../shared/models/user.dart';
import 'auth_repository.dart';

/// [AuthRepository] backed by the Pocket Studio Cloudflare Worker.
///
/// The worker implements **Telegram-gated registration**: a new user is stored
/// as `pending` and the admin is notified via the Telegram bot. Only after the
/// admin approves can the user log in. This repository talks to the worker over
/// HTTPS and keeps the session token in the secure vault.
class CloudflareAuthRepository implements AuthRepository {
  CloudflareAuthRepository({
    required String baseUrl,
    required TokenStore tokenStore,
    ApiClient? api,
  }) : _base = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _tokens = tokenStore,
       _api = api ?? ApiClient();

  final String _base;
  final TokenStore _tokens;
  final ApiClient _api;

  String _idFor(String email) => 'cf_${email.hashCode.abs().toRadixString(16)}';

  PsUser _userFrom(Map<String, dynamic> json) {
    final email = json['email'] as String? ?? '';
    return PsUser(
      id: _idFor(email),
      email: email,
      displayName: json['displayName'] as String?,
      emailVerified: false,
      createdAt: DateTime.now(),
      authProvider: 'cloudflare_telegram',
    );
  }

  String? _statusError(Map<String, dynamic> body, int status) {
    final code = body['error'] as String?;
    if (status == 403 && code == 'pending_approval') {
      return 'အကောင့်ကို admin (Telegram) မှ အတည်ပြုရန် စောင့်ဆိုင်းနေပါသည်။ '
          'Approve ဖြစ်ပြီးမှ Login ဝင်နိုင်ပါမည်။';
    }
    if (status == 403 && code == 'rejected') {
      return 'သင့်အကောင့်ကို admin မှ ပယ်ချထားပါသည်။';
    }
    if (status == 409 && code == 'email_exists') {
      return 'ဒီအီးမေးလ်နဲ့ အကောင့်ရှိပြီးဖြစ်ပါသည်။';
    }
    if ((status == 400 || status == 401) && code == 'invalid_credentials') {
      return 'အီးမေးလ် သို့မဟုတ် စကားဝှက် မှားနေပါသည်။';
    }
    return null;
  }

  void _toException(Map<String, dynamic> body, int status) {
    final message =
        _statusError(body, status) ??
        (body['error']?.toString() ?? 'Auth service error (HTTP $status).');
    throw ValidationException(message);
  }

  @override
  Future<PsUser?> currentUser() async {
    final token = await _tokens.read();
    if (token == null) return null;
    try {
      final res = await _api.get(
        '$_base/api/me',
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final body = _decodeBody(res);
        return _userFrom(body['user'] as Map<String, dynamic>? ?? {});
      }
      if (res.statusCode == 401) {
        await _tokens.clear();
        return null;
      }
      return null;
    } on AppException {
      return null;
    }
  }

  @override
  Future<PsUser> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final res = await _api.post(
      '$_base/api/register',
      headers: _jsonHeaders,
      body: {
        'email': email.trim(),
        'password': password,
        'displayName': displayName?.trim(),
      },
    );
    final body = _decodeBody(res);
    if (res.statusCode == 201) {
      throw ValidationException(
        'Register တင်သွင်းပြီးပါပြီ — admin (Telegram) Approve လုပ်ပြီးမှ Login ဝင်နိုင်ပါမည်။',
      );
    }
    _toException(body, res.statusCode);
    throw AppException('Registration failed.');
  }

  @override
  Future<PsUser> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post(
      '$_base/api/login',
      headers: _jsonHeaders,
      body: {'email': email.trim(), 'password': password},
    );
    final body = _decodeBody(res);
    if (res.statusCode == 200) {
      final token = body['token'] as String?;
      if (token == null)
        throw ValidationException('Auth service returned no session.');
      await _tokens.write(token);
      return _userFrom(body['user'] as Map<String, dynamic>? ?? {});
    }
    _toException(body, res.statusCode);
    throw AppException('Login failed.');
  }

  @override
  Future<void> logout() async {
    final token = await _tokens.read();
    if (token != null) {
      try {
        await _api.post(
          '$_base/api/logout',
          headers: {'Authorization': 'Bearer $token'},
        );
      } on AppException {
        // Server session may already be gone; clear locally regardless.
      }
    }
    await _tokens.clear();
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    final res = await _api.post(
      '$_base/api/request-reset',
      headers: _jsonHeaders,
      body: {'email': email.trim()},
    );
    if (res.statusCode != 200) _toException(_decodeBody(res), res.statusCode);
  }

  @override
  Future<PsUser> markEmailVerified(PsUser user) async => user;

  @override
  Future<void> deleteAccount(PsUser user) async {
    final token = await _tokens.read();
    if (token != null) {
      final res = await _api.delete(
        '$_base/api/account',
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200) _toException(_decodeBody(res), res.statusCode);
    }
    await _tokens.clear();
  }

  Map<String, String> get _jsonHeaders => {'Content-Type': 'application/json'};

  static Map<String, dynamic> _decodeBody(http.Response res) {
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
