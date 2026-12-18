import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../network/api_exception.dart';
import 'auth_models.dart';

export '../network/api_exception.dart';

class AuthApi {
  AuthApi({http.Client? client, String Function()? baseUrl})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _baseUrl = baseUrl ?? (() => AppConfig.apiBaseUrl);

  final http.Client _client;
  final bool _ownsClient;
  final String Function() _baseUrl;

  String get _base => _baseUrl().replaceFirst(RegExp(r'/+$'), '');

  Uri _uri(String path) => Uri.parse('$_base$path');

  Map<String, String> _headers({String? token, bool jsonBody = false}) {
    return <String, String>{
      'Accept': 'application/json',
      if (jsonBody) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<AuthSession> register(String email, String password) {
    return _sessionRequest(
      path: '/api/v1/auth/register',
      email: email,
      password: password,
      expectedStatus: 201,
    );
  }

  Future<AuthSession> login(String email, String password) {
    return _sessionRequest(
      path: '/api/v1/auth/login',
      email: email,
      password: password,
      expectedStatus: 200,
    );
  }

  Future<AuthSession> _sessionRequest({
    required String path,
    required String email,
    required String password,
    required int expectedStatus,
  }) async {
    final response = await _client.post(
      _uri(path),
      headers: _headers(jsonBody: true),
      body: jsonEncode(<String, String>{'email': email, 'password': password}),
    );
    _throwIfError(response, expectedStatus);
    try {
      return AuthSession.fromJson(_decodeObject(response));
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  Future<AuthUser> me(String token) async {
    final response = await _client.get(
      _uri('/api/v1/me'),
      headers: _headers(token: token),
    );
    _throwIfError(response, 200);
    final payload = _decodeObject(response);
    final user = payload['user'];
    if (user is! Map<String, dynamic>) {
      throw const ApiException(
        statusCode: 200,
        message: 'Invalid user payload',
        code: 'invalid-response',
      );
    }
    try {
      return AuthUser.fromJson(user);
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  Future<void> logout(String token) async {
    final response = await _client.post(
      _uri('/api/v1/auth/logout'),
      headers: _headers(token: token),
    );
    _throwIfError(response, 200);
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    if (response.body.isEmpty) {
      return <String, dynamic>{};
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Response is not a JSON object');
    }
    return decoded;
  }

  void _throwIfError(http.Response response, int expectedStatus) {
    if (response.statusCode == expectedStatus) {
      return;
    }
    Map<String, dynamic>? payload;
    try {
      payload = _decodeObject(response);
    } on Object {
      payload = null;
    }
    final message = payload?['error'] is String
        ? payload!['error'] as String
        : 'Request failed (${response.statusCode})';
    final code = payload?['code'] is String ? payload!['code'] as String : null;
    throw ApiException(
      statusCode: response.statusCode,
      message: message,
      code: code,
    );
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
