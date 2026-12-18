import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../network/api_exception.dart';
import 'team_models.dart';

class TeamApi {
  TeamApi({http.Client? client, String Function()? baseUrl})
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

  Future<List<Team>> listTeams({required String token}) async {
    final response = await _client.get(
      _uri('/api/v1/teams'),
      headers: _headers(token: token),
    );
    _throwIfError(response, 200);
    try {
      final payload = _decodeObject(response);
      final rawTeams = payload['teams'];
      if (rawTeams is! List) {
        throw const FormatException('Missing or invalid list: teams');
      }
      return rawTeams
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Missing or invalid object: teams[]');
            }
            return Team.fromJson(item);
          })
          .toList();
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  Future<Team> createTeam({
    required String token,
    required String name,
  }) {
    return _teamRequest(
      method: 'POST',
      path: '/api/v1/teams',
      token: token,
      body: <String, dynamic>{'name': name},
      expectedStatus: 201,
    );
  }

  Future<Team> joinTeam({
    required String token,
    required String inviteCode,
  }) {
    return _teamRequest(
      method: 'POST',
      path: '/api/v1/teams/join',
      token: token,
      body: <String, dynamic>{'inviteCode': inviteCode},
      expectedStatus: 200,
    );
  }

  Future<Team> regenerateInviteCode({
    required String token,
    required String teamId,
  }) {
    return _teamRequest(
      method: 'POST',
      path: '/api/v1/teams/${Uri.encodeComponent(teamId)}/invite-code',
      token: token,
      expectedStatus: 200,
    );
  }

  Future<Team> _teamRequest({
    required String method,
    required String path,
    required String token,
    required int expectedStatus,
    Map<String, dynamic>? body,
  }) async {
    final uri = _uri(path);
    final headers = _headers(token: token, jsonBody: body != null);
    final response = method == 'GET'
        ? await _client.get(uri, headers: headers)
        : await _client.post(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
    _throwIfError(response, expectedStatus);
    try {
      return Team.fromJson(_decodeObject(response));
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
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
