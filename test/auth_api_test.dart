import 'dart:convert';

import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object payload, int status) {
  return http.Response(
    jsonEncode(payload),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  test('defaults to remote and offers local preset', () {
    expect(ApiEnvironment.remote.baseUrl, 'https://asfaloth.ebichu.cc');
    expect(ApiEnvironment.local.baseUrl, 'http://localhost:5173');
    expect(AppConfig.environment.value, isNotNull);
  });

  test('login posts contract payload and parses session', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return _json({
        'user': {
          'id': 'u1',
          'email': 'linyi@asfaloth.app',
          'createdAt': 1766000000,
        },
        'token': 'token-123',
        'expiresAt': 1768592000,
      }, 200);
    });

    final api = AuthApi(
      client: client,
      baseUrl: () => 'http://localhost:5173/',
    );
    final session = await api.login('linyi@asfaloth.app', 'password123');

    expect(captured.method, 'POST');
    expect(captured.url.toString(), 'http://localhost:5173/api/v1/auth/login');
    expect(captured.headers['content-type'], 'application/json');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body, {'email': 'linyi@asfaloth.app', 'password': 'password123'});
    expect(session.user.id, 'u1');
    expect(session.user.email, 'linyi@asfaloth.app');
    expect(session.token, 'token-123');
    expect(session.expiresAt, 1768592000);
  });

  test('register accepts 201 and returns session', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/auth/register');
      return _json({
        'user': {
          'id': 'u2',
          'email': 'new@example.com',
          'createdAt': 1766000000,
        },
        'token': 'token-456',
        'expiresAt': 1768592000,
      }, 201);
    });
    final api = AuthApi(client: client, baseUrl: () => 'http://localhost:5173');
    final session = await api.register('new@example.com', 'password123');
    expect(session.token, 'token-456');
  });

  test('me sends bearer token and unwraps user', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/me');
      expect(request.headers['authorization'], 'Bearer token-123');
      return _json({
        'user': {
          'id': 'u1',
          'email': 'linyi@asfaloth.app',
          'createdAt': 1766000000,
        },
      }, 200);
    });
    final api = AuthApi(client: client, baseUrl: () => 'http://localhost:5173');
    final user = await api.me('token-123');
    expect(user.email, 'linyi@asfaloth.app');
  });

  test('logout sends bearer token', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/auth/logout');
      expect(request.headers['authorization'], 'Bearer token-123');
      return _json({'success': true}, 200);
    });
    final api = AuthApi(client: client, baseUrl: () => 'http://localhost:5173');
    await api.logout('token-123');
  });

  test('maps auth error codes to user messages', () async {
    final client = MockClient((request) async {
      return _json({
        'error': 'Invalid e-mail or password',
        'code': 'invalid-credentials',
      }, 401);
    });
    final api = AuthApi(client: client, baseUrl: () => 'http://localhost:5173');
    await expectLater(
      api.login('linyi@asfaloth.app', 'wrongpass'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.code, 'code', 'invalid-credentials')
            .having((e) => e.displayMessage, 'displayMessage', '邮箱或密码错误'),
      ),
    );
  });
}
