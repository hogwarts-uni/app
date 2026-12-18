import 'dart:async';

import 'package:flutter/foundation.dart';

import 'auth_api.dart';
import 'auth_models.dart';
import 'auth_session_store.dart';

/// Owns the current auth session and exposes login/register/logout operations.
class AuthController extends ChangeNotifier {
  AuthController(
    this._api, {
    AuthSessionStore? sessionStore,
    AuthUser? initialUser,
    String? initialToken,
  })  : _sessionStore = sessionStore ?? InMemoryAuthSessionStore(),
        _user = initialUser,
        _token = initialToken,
        _seeded = initialUser != null || initialToken != null;

  final AuthApi _api;
  final AuthSessionStore _sessionStore;
  final bool _seeded;
  AuthUser? _user;
  String? _token;
  bool _busy = false;
  bool _restoring = false;
  bool _restored = false;
  String? _error;

  AuthUser? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _user != null && _token != null;
  bool get busy => _busy;
  bool get restoring => _restoring;
  String? get error => _error;

  /// Restores a persisted session on startup when it is still valid.
  Future<void> restoreSession() async {
    if (_restored) {
      return;
    }
    _restored = true;
    if (_seeded) {
      return;
    }
    _restoring = true;
    notifyListeners();
    try {
      final session = await _sessionStore.read();
      if (session != null) {
        final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        if (session.expiresAt > nowSeconds) {
          if (_user == null && _token == null) {
            _user = session.user;
            _token = session.token;
          }
        } else {
          await _sessionStore.clear();
        }
      }
    } on Object {
      // Unreadable storage must not block startup; begin logged out.
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }

  Future<bool> login(String email, String password) {
    return _run(() => _api.login(email, password));
  }

  Future<bool> register(String email, String password) {
    return _run(() => _api.register(email, password));
  }

  Future<bool> _run(Future<AuthSession> Function() request) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final session = await request();
      _user = session.user;
      _token = session.token;
      try {
        await _sessionStore.write(session);
      } on Object {
        // Keep the in-memory session even if persistence is unavailable.
      }
      return true;
    } on ApiException catch (error) {
      _error = error.displayMessage;
      return false;
    } on Object {
      _error = '网络请求失败，请检查后端服务与 API 地址';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> refreshMe() async {
    final currentToken = _token;
    if (currentToken == null) {
      return false;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _user = await _api.me(currentToken);
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        _user = null;
        _token = null;
        try {
          await _sessionStore.clear();
        } on Object {
          // Ignore storage failures while invalidating the session.
        }
      }
      _error = error.displayMessage;
      return false;
    } on Object {
      _error = '网络请求失败，请检查后端服务与 API 地址';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final currentToken = _token;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      if (currentToken != null) {
        try {
          await _api.logout(currentToken);
        } on Object {
          // The local session must still be cleared if revocation fails.
        }
      }
      try {
        await _sessionStore.clear();
      } on Object {
        // Ignore storage failures while signing out.
      }
    } finally {
      _user = null;
      _token = null;
      _busy = false;
      notifyListeners();
    }
  }

  /// Clears the local session without calling the backend (e.g. changing API env).
  void clearSession() {
    _user = null;
    _token = null;
    _error = null;
    _busy = false;
    notifyListeners();
    unawaited(_clearStoredSession());
  }

  Future<void> _clearStoredSession() async {
    try {
      await _sessionStore.clear();
    } on Object {
      // Ignore storage failures while clearing the local session.
    }
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}
