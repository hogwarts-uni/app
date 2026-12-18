import 'dart:convert';

import 'package:asfaloth/core/network/api_exception.dart';
import 'package:asfaloth/core/teams/team_api.dart';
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

Map<String, dynamic> _teamJson({
  String id = 'team-1',
  String name = '早餐小队',
  String inviteCode = 'CODE1234',
  bool isFounder = true,
  List<Map<String, dynamic>>? members,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'founderId': 'user-1',
    'isFounder': isFounder,
    'inviteCode': inviteCode,
    'createdAt': 1797567000,
    'members':
        members ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'user-1',
            'displayName': null,
            'avatar': <String, dynamic>{
              'initial': 'L',
              'bgColor': '#F0ABFC',
            },
          },
        ],
  };
}

void main() {
  test('listTeams sends bearer token and parses teams', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return _json({
        'teams': [_teamJson()],
      }, 200);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://localhost:5173');

    final teams = await api.listTeams(token: 'token-123');

    expect(captured.method, 'GET');
    expect(captured.url.toString(), 'http://localhost:5173/api/v1/teams');
    expect(captured.headers['authorization'], 'Bearer token-123');
    expect(teams, hasLength(1));
    expect(teams.first.name, '早餐小队');
    expect(teams.first.isFounder, isTrue);
    expect(teams.first.members.single.avatar.initial, 'L');
  });

  test('createTeam, joinTeam, and regenerateInviteCode send expected requests', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/v1/teams/join') {
        return _json(_teamJson(name: '朋友团队', isFounder: false), 200);
      }
      if (request.url.path.endsWith('/invite-code')) {
        return _json(_teamJson(inviteCode: 'NEWCODE1'), 200);
      }
      return _json(_teamJson(id: 'team-new', name: '新团队'), 201);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://localhost:5173');

    final created = await api.createTeam(token: 'token-123', name: '新团队');
    expect(created.name, '新团队');
    expect(requests.last.url.path, '/api/v1/teams');
    expect(requests.last.method, 'POST');
    expect(requests.last.headers['authorization'], 'Bearer token-123');
    expect(jsonDecode(requests.last.body), {'name': '新团队'});

    final joined = await api.joinTeam(token: 'token-123', inviteCode: 'CODE1234');
    expect(joined.name, '朋友团队');
    expect(joined.isFounder, isFalse);
    expect(requests.last.url.path, '/api/v1/teams/join');
    expect(jsonDecode(requests.last.body), {'inviteCode': 'CODE1234'});

    final regenerated = await api.regenerateInviteCode(
      token: 'token-123',
      teamId: 'team 1',
    );
    expect(regenerated.inviteCode, 'NEWCODE1');
    expect(requests.last.url.path, '/api/v1/teams/team%201/invite-code');
  });

  test('maps team API errors to readable messages', () async {
    final client = MockClient((request) async {
      return _json({
        'error': 'Team name is already taken',
        'code': 'team-name-taken',
      }, 409);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://localhost:5173');

    await expectLater(
      api.createTeam(token: 'token-123', name: '新团队'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 409)
            .having((error) => error.displayMessage, 'displayMessage', '团队名称已存在'),
      ),
    );
  });
}
