import 'dart:convert';

import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/auth/auth_controller.dart';
import 'package:asfaloth/core/auth/auth_models.dart';
import 'package:asfaloth/core/auth/auth_scope.dart';
import 'package:asfaloth/core/designsystem/asfaloth_theme.dart';
import 'package:asfaloth/core/teams/team_api.dart';
import 'package:asfaloth/feature/teams/presentation/team_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const AuthUser _testUser = AuthUser(
  id: 'user-1',
  email: 'linyi@asfaloth.app',
  createdAt: 1766000000,
);

http.Response _json(Object payload, int status) {
  return http.Response(
    jsonEncode(payload),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

Map<String, dynamic> _memberJson(String id, String initial, String color) {
  return <String, dynamic>{
    'id': id,
    'displayName': null,
    'avatar': <String, dynamic>{'initial': initial, 'bgColor': color},
  };
}

Map<String, dynamic> _teamJson({
  required String id,
  required String name,
  required String inviteCode,
  required bool isFounder,
  required List<Map<String, dynamic>> members,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'founderId': isFounder ? 'user-1' : 'user-2',
    'isFounder': isFounder,
    'inviteCode': inviteCode,
    'createdAt': 1797567000,
    'members': members,
  };
}

Widget _wrap(TeamApi api) {
  final controller = AuthController(
    AuthApi(baseUrl: () => 'http://test.local'),
    initialUser: _testUser,
    initialToken: 'token-123',
  );
  return AuthScope(
    controller: controller,
    child: MaterialApp(
      theme: AsfalothTheme.dark(),
      home: TeamPage(teamApi: api),
    ),
  );
}

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('renders team list, avatars, and dashed create entry', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/v1/teams') {
        return _json({
          'teams': [
            _teamJson(
              id: 'team-1',
              name: '早餐小队',
              inviteCode: 'CODE1234',
              isFounder: true,
              members: [
                _memberJson('user-1', 'L', '#F0ABFC'),
                _memberJson('user-2', 'D', '#C4B5FD'),
              ],
            ),
            _teamJson(
              id: 'team-2',
              name: '朋友团队',
              inviteCode: 'FRIEND99',
              isFounder: false,
              members: [_memberJson('user-3', 'T', '#6EE7B7')],
            ),
          ],
        }, 200);
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(_wrap(api));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('team-page')), findsOneWidget);
    expect(find.text('饮食男女'), findsOneWidget);
    expect(find.text('早餐小队'), findsOneWidget);
    expect(find.text('朋友团队'), findsOneWidget);
    expect(find.byKey(const Key('team-item-team-1')), findsOneWidget);
    expect(find.byKey(const Key('team-item-team-2')), findsOneWidget);
    expect(find.byKey(const Key('create-team-entry')), findsOneWidget);
    expect(find.byKey(const Key('team-invite-code-button')), findsOneWidget);
    expect(find.text('L'), findsWidgets);
    expect(find.text('D'), findsWidgets);
    expect(find.text('T'), findsWidgets);
  });

  testWidgets('team detail shows grid, invite code, copy, and founder regenerate', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final requests = <http.Request>[];
    var inviteCode = 'CODE1234';
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET' && request.url.path == '/api/v1/teams') {
        return _json({
          'teams': [
            _teamJson(
              id: 'team-1',
              name: '早餐小队',
              inviteCode: inviteCode,
              isFounder: true,
              members: [
                _memberJson('user-1', 'L', '#F0ABFC'),
                _memberJson('user-2', 'D', '#C4B5FD'),
              ],
            ),
            _teamJson(
              id: 'team-2',
              name: '朋友团队',
              inviteCode: 'FRIEND99',
              isFounder: false,
              members: [_memberJson('user-3', 'T', '#6EE7B7')],
            ),
          ],
        }, 200);
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/teams/team-1/invite-code') {
        inviteCode = 'NEWCODE2';
        return _json(
          _teamJson(
            id: 'team-1',
            name: '早餐小队',
            inviteCode: inviteCode,
            isFounder: true,
            members: [
              _memberJson('user-1', 'L', '#F0ABFC'),
              _memberJson('user-2', 'D', '#C4B5FD'),
            ],
          ),
          200,
        );
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(_wrap(api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('team-item-team-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-detail-sheet')), findsOneWidget);
    expect(find.byKey(const Key('team-member-grid')), findsOneWidget);
    expect(find.byKey(const Key('team-invite-code')), findsOneWidget);
    expect(find.text('CODE1234'), findsOneWidget);
    expect(find.byKey(const Key('copy-invite-code-button')), findsOneWidget);
    expect(find.byKey(const Key('regenerate-invite-code-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('regenerate-invite-code-button')));
    await tester.pumpAndSettle();
    expect(
      requests.where(
        (request) =>
            request.method == 'POST' &&
            request.url.path == '/api/v1/teams/team-1/invite-code',
      ),
      hasLength(1),
    );
    expect(find.text('NEWCODE2'), findsOneWidget);
    expect(find.text('邀请码已更新'), findsOneWidget);

    await tester.tap(find.byKey(const Key('close-team-sheet')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-detail-sheet')), findsNothing);

    await tester.tap(find.byKey(const Key('team-item-team-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-detail-sheet')), findsOneWidget);
    expect(find.byKey(const Key('regenerate-invite-code-button')), findsNothing);
  });

  testWidgets('joins team via invite code sheet and shows errors', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET' && request.url.path == '/api/v1/teams') {
        return _json({'teams': <Object>[]}, 200);
      }
      if (request.method == 'POST' && request.url.path == '/api/v1/teams/join') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['inviteCode'] != 'JOIN1234') {
          return _json({
            'error': 'Invalid invite code',
            'code': 'invalid-invite-code',
          }, 404);
        }
        return _json(
          _teamJson(
            id: 'team-joined',
            name: '新加入团队',
            inviteCode: 'JOIN1234',
            isFounder: false,
            members: [_memberJson('user-1', 'L', '#F0ABFC')],
          ),
          200,
        );
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(_wrap(api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('team-invite-code-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('join-team-sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('join-team-invite-input')),
      'BADCODE1',
    );
    await tester.tap(find.byKey(const Key('join-team-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('join-team-error')), findsOneWidget);
    expect(find.text('邀请码无效'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('join-team-invite-input')),
      'JOIN1234',
    );
    await tester.tap(find.byKey(const Key('join-team-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('join-team-sheet')), findsNothing);
    expect(find.text('新加入团队'), findsOneWidget);
    final joinRequest = requests.lastWhere(
      (request) => request.url.path == '/api/v1/teams/join',
    );
    expect(jsonDecode(joinRequest.body), {'inviteCode': 'JOIN1234'});
  });

  testWidgets('creates a team from the dashed entry sheet', (tester) async {
    _usePhoneViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET' && request.url.path == '/api/v1/teams') {
        return _json({'teams': <Object>[]}, 200);
      }
      if (request.method == 'POST' && request.url.path == '/api/v1/teams') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return _json(
          _teamJson(
            id: 'team-created',
            name: body['name'] as String,
            inviteCode: 'NEWTEAM1',
            isFounder: true,
            members: [_memberJson('user-1', 'L', '#F0ABFC')],
          ),
          201,
        );
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final api = TeamApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(_wrap(api));
    await tester.pumpAndSettle();
    expect(find.textContaining('还没有加入团队'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-team-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-team-sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('create-team-name-input')),
      '晚餐俱乐部',
    );
    await tester.tap(find.byKey(const Key('create-team-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-team-sheet')), findsNothing);
    expect(find.text('晚餐俱乐部'), findsOneWidget);
    final createRequest = requests.lastWhere(
      (request) =>
          request.method == 'POST' && request.url.path == '/api/v1/teams',
    );
    expect(jsonDecode(createRequest.body), {'name': '晚餐俱乐部'});
  });
}
