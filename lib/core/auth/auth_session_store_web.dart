import 'dart:convert';

import 'package:web/web.dart' as web;

import 'auth_models.dart';
import 'auth_session_store.dart';

const String _sessionKey = 'asfaloth.auth.session';

/// Browser storage adapter used by Flutter web and the widget-preview scaffold.
///
/// Browser storage is not OS-level secure storage; it exists so local
/// debugging and widget previews can keep a session across reloads.
class WebAuthSessionStore implements AuthSessionStore {
  @override
  Future<AuthSession?> read() async {
    final raw = web.window.localStorage.getItem(_sessionKey);
    if (raw == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AuthSession.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      // Corrupt or obsolete payloads are discarded below.
    }
    await clear();
    return null;
  }

  @override
  Future<void> write(AuthSession session) async {
    web.window.localStorage.setItem(_sessionKey, jsonEncode(session.toJson()));
  }

  @override
  Future<void> clear() async {
    web.window.localStorage.removeItem(_sessionKey);
  }
}

AuthSessionStore createPlatformAuthSessionStore() => WebAuthSessionStore();
