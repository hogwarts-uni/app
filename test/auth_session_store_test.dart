import 'dart:convert';

import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/auth/auth_controller.dart';
import 'package:asfaloth/core/auth/auth_models.dart';
import 'package:asfaloth/core/auth/auth_session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

AuthSession _session({int? expiresAt}) {
  final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return AuthSession(
    user: const AuthUser(
      id: 'u1',
      email: 'linyi@asfaloth.app',
      createdAt: 1766000000,
    ),
    token: 'token-123',
    expiresAt: expiresAt ?? nowSeconds + 3600,
  );
}

http.Response _json(Object payload, int status) {
  return http.Response(
    jsonEncode(payload),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  test('session model round-trips through JSON', () {
    final session = _session();
    final decoded = AuthSession.fromJson(
      Map<String, dynamic>.from(jsonDecode(jsonEncode(session.toJson())) as Map),
    );
    expect(decoded.user.id, 'u1');
    expect(decoded.user.email, 'linyi@asfaloth.app');
    expect(decoded.user.createdAt, 1766000000);
    expect(decoded.token, 'token-123');
    expect(decoded.expiresAt, session.expiresAt);
  });

  test('InMemoryAuthSessionStore read/write/clear', () async {
    final store = InMemoryAuthSessionStore();
    expect(await store.read(), isNull);
    await store.write(_session());
    expect((await store.read())?.token, 'token-123');
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('restoreSession restores a valid persisted session', () async {
    final store = InMemoryAuthSessionStore(initialSession: _session());
    final controller = AuthController(
      AuthApi(baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
    );
    await controller.restoreSession();
    expect(controller.restoring, isFalse);
    expect(controller.isAuthenticated, isTrue);
    expect(controller.user?.email, 'linyi@asfaloth.app');
    expect(controller.token, 'token-123');
  });

  test('restoreSession discards an expired persisted session', () async {
    final expired = _session(
      expiresAt:
          (DateTime.now().millisecondsSinceEpoch ~/ 1000) - 10,
    );
    final store = InMemoryAuthSessionStore(initialSession: expired);
    final controller = AuthController(
      AuthApi(baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
    );
    await controller.restoreSession();
    expect(controller.isAuthenticated, isFalse);
    expect(await store.read(), isNull);
  });

  test('restoreSession does not override a seeded preview session', () async {
    final expired = _session(expiresAt: 1);
    final store = InMemoryAuthSessionStore(initialSession: expired);
    final controller = AuthController(
      AuthApi(baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
      initialUser: const AuthUser(
        id: 'seed',
        email: 'preview@asfaloth.app',
        createdAt: 1,
      ),
      initialToken: 'seed-token',
    );
    await controller.restoreSession();
    expect(controller.user?.email, 'preview@asfaloth.app');
    expect(controller.token, 'seed-token');
  });

  test('login persists the session and logout clears it', () async {
    final store = InMemoryAuthSessionStore();
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return _json({
          'user': {
            'id': 'u1',
            'email': 'linyi@asfaloth.app',
            'createdAt': 1766000000,
          },
          'token': 'token-123',
          'expiresAt': sessionExpiresAt(),
        }, 200);
      }
      if (request.url.path == '/api/v1/auth/logout') {
        return _json({'success': true}, 200);
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final controller = AuthController(
      AuthApi(client: client, baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
    );
    await controller.restoreSession();
    expect(controller.isAuthenticated, isFalse);

    final ok = await controller.login('linyi@asfaloth.app', 'password123');
    expect(ok, isTrue);
    expect((await store.read())?.token, 'token-123');
    expect((await store.read())?.user.email, 'linyi@asfaloth.app');

    final restored = AuthController(
      AuthApi(client: client, baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
    );
    await restored.restoreSession();
    expect(restored.isAuthenticated, isTrue);
    expect(restored.user?.email, 'linyi@asfaloth.app');

    await restored.logout();
    expect(restored.isAuthenticated, isFalse);
    expect(await store.read(), isNull);
  });

  test('clearSession clears the persisted session', () async {
    final store = InMemoryAuthSessionStore(initialSession: _session());
    final controller = AuthController(
      AuthApi(baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
      initialUser: _session().user,
      initialToken: _session().token,
    );
    controller.clearSession();
    expect(controller.isAuthenticated, isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(await store.read(), isNull);
  });

  test('401 refreshMe invalidates the persisted session', () async {
    final store = InMemoryAuthSessionStore(initialSession: _session());
    final client = MockClient((request) async {
      return _json({'error': 'Unauthorized'}, 401);
    });
    final controller = AuthController(
      AuthApi(client: client, baseUrl: () => 'http://test.invalid'),
      sessionStore: store,
    );
    await controller.restoreSession();
    expect(controller.isAuthenticated, isTrue);

    final ok = await controller.refreshMe();
    expect(ok, isFalse);
    expect(controller.isAuthenticated, isFalse);
    expect(await store.read(), isNull);
  });
}

int sessionExpiresAt() {
  return (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
}
