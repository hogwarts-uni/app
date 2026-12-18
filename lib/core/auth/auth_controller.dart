import 'package:flutter/foundation.dart';

import 'auth_api.dart';
import 'auth_models.dart';

/// Owns the current auth session and exposes login/register/logout operations.
class AuthController extends ChangeNotifier {
  AuthController(this._api, {AuthUser? initialUser, String? initialToken})
      : _user = initialUser,
        _token = initialToken;

  final AuthApi _api;
  AuthUser? _user;
  String? _token;
  bool _busy = false;
  String? _error;

  AuthUser? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _user != null && _token != null;
  bool get busy => _busy;
  String? get error => _error;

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
        await _api.logout(currentToken);
      }
    } on Object {
      // The local session must still be cleared if revocation fails.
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
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}
