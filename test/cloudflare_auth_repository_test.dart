import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/common/security/token_store.dart';
import 'package:pocket_studio/core/network/api_client.dart';
import 'package:pocket_studio/feature/authentication/data/cloudflare_auth_repository.dart';


MockClient _client() {
  return MockClient((request) async {
    final path = request.url.path;
    if (path == '/api/login') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['email'] == 'pending@test.dev') {
        return http.Response('{"error":"pending_approval"}', 403,
            headers: {'content-type': 'application/json'});
      }
      return http.Response(
          '{"token":"tok123","user":{"email":"ok@test.dev","displayName":"OK","status":"approved"}}',
          200,
          headers: {'content-type': 'application/json'});
    }
    if (path == '/api/register') {
      return http.Response('{"status":"pending","user":{"email":"new@test.dev"}}',
          201,
          headers: {'content-type': 'application/json'});
    }
    if (path == '/api/me') {
      final auth = request.headers['authorization'];
      if (auth == 'Bearer tok123') {
        return http.Response(
            '{"user":{"email":"ok@test.dev","displayName":"OK","status":"approved"}}',
            200,
            headers: {'content-type': 'application/json'});
      }
      return http.Response('{"error":"unauthorized"}', 401,
          headers: {'content-type': 'application/json'});
    }
    if (path == '/api/logout') {
      return http.Response('{"ok":true}', 200,
          headers: {'content-type': 'application/json'});
    }
    return http.Response('{"error":"not_found"}', 404,
        headers: {'content-type': 'application/json'});
  });
}

void main() {
  late MemoryTokenStore tokens;
  late CloudflareAuthRepository repo;

  setUp(() {
    tokens = MemoryTokenStore();
    repo = CloudflareAuthRepository(
        baseUrl: 'https://auth.test',
        tokenStore: tokens,
        api: ApiClient(httpClient: _client()));
  });

  test('register is gated on Telegram approval (no session created)', () async {
    await expectLater(
      repo.register(email: 'new@test.dev', password: 'longenough1'),
      throwsA(isA<ValidationException>()),
    );
    expect(await tokens.read(), isNull);
  });

  test('login for pending account surfaces the approval message', () async {
    try {
      await repo.login(email: 'pending@test.dev', password: 'longenough1');
      fail('should have thrown');
    } on ValidationException catch (e) {
      // Message is localized (Burmese); the platform name stays in Latin.
      expect(e.message, contains('Telegram'));
    }
    expect(await tokens.read(), isNull);
  });

  test('login stores token and returns a cloudflare user', () async {
    final user = await repo.login(email: 'ok@test.dev', password: 'longenough1');
    expect(await tokens.read(), 'tok123');
    expect(user.email, 'ok@test.dev');
    expect(user.authProvider, 'cloudflare_telegram');
  });

  test('currentUser restores from the stored session', () async {
    await tokens.write('tok123');
    final user = await repo.currentUser();
    expect(user, isNotNull);
    expect(user!.email, 'ok@test.dev');
  });

  test('currentUser clears an invalid session', () async {
    await tokens.write('expired');
    final user = await repo.currentUser();
    expect(user, isNull);
    expect(await tokens.read(), isNull);
  });

  test('logout clears the token', () async {
    await tokens.write('tok123');
    await repo.logout();
    expect(await tokens.read(), isNull);
  });
}
