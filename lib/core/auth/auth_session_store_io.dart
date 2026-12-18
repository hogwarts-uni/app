import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_models.dart';
import 'auth_session_store.dart';

const String _sessionKey = 'asfaloth.auth.session';

/// Secure storage adapter for Android (Keystore) and iOS/desktop (Keychain).
class SecureAuthSessionStore implements AuthSessionStore {
  SecureAuthSessionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<AuthSession?> read() async {
    final raw = await _storage.read(key: _sessionKey);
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
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode(session.toJson()),
    );
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _sessionKey);
  }
}

AuthSessionStore createPlatformAuthSessionStore() => SecureAuthSessionStore();
