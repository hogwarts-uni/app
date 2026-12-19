import 'dart:async';
import 'dart:convert';

import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/auth/auth_controller.dart';
import 'package:asfaloth/core/auth/auth_models.dart';
import 'package:asfaloth/core/auth/auth_scope.dart';
import 'package:asfaloth/core/designsystem/asfaloth_theme.dart';
import 'package:asfaloth/core/posts/post_api.dart';
import 'package:asfaloth/core/teams/team_api.dart';
import 'package:asfaloth/feature/feed/presentation/feed_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const AuthUser _me = AuthUser(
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

Map<String, dynamic> _postJson({
  required String id,
  required String authorId,
  required String displayName,
  required String initial,
  required String mealType,
  required int totalCalories,
  required int createdAt,
  required List<int> photoCalories,
  int likeCount = 0,
  bool likedByMe = false,
}) {
  return <String, dynamic>{
    'id': id,
    'author': <String, dynamic>{
      'id': authorId,
      'displayName': displayName,
      'avatar': <String, dynamic>{'initial': initial, 'bgColor': '#C4B5FD'},
    },
    'createdAt': createdAt,
    'mealType': mealType,
    'totalCalories': totalCalories,
    'photos': <Map<String, dynamic>>[
      for (var index = 0; index < photoCalories.length; index += 1)
        <String, dynamic>{
          'id': '$id-photo-$index',
          'r2Key': 'photos/$authorId/$id-$index.jpg',
          'position': index,
          'totalCalories': photoCalories[index],
          'caloriesSource': 'manual',
          'llmResults': <Object>[],
          'contentUrl': 'http://test.local/$id-$index.jpg',
        },
    ],
    'likes': <String, dynamic>{'count': likeCount, 'likedByMe': likedByMe},
  };
}

Map<String, dynamic> _teamJson() {
  return <String, dynamic>{
    'id': 'team-1',
    'name': '早餐小队',
    'founderId': 'user-2',
    'isFounder': false,
    'inviteCode': 'CODE1234',
    'createdAt': 1797567000,
    'members': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'user-2',
        'displayName': 'demo',
        'avatar': <String, dynamic>{'initial': 'D', 'bgColor': '#C4B5FD'},
      },
      <String, dynamic>{
        'id': 'user-3',
        'displayName': 'third',
        'avatar': <String, dynamic>{'initial': 'T', 'bgColor': '#6EE7B7'},
      },
    ],
  };
}

Widget _wrap(PostApi postApi, TeamApi teamApi) {
  final auth = AuthController(
    AuthApi(baseUrl: () => 'http://test.local'),
    initialUser: _me,
    initialToken: 'token-123',
  );
  return AuthScope(
    controller: auth,
    child: MaterialApp(
      theme: AsfalothTheme.dark(),
      home: FeedPage(postApi: postApi, teamApi: teamApi),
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
  setUp(() {
    PostApi.clearCachedPosts();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('renders feed pages, carousel, info tags, and like toggle', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final postRequests = <http.Request>[];
    var liked = false;
    var likeCount = 3;
    final postClient = MockClient((request) async {
      postRequests.add(request);
      if (request.method == 'GET' && request.url.path == '/api/v1/posts') {
        final cursor = request.url.queryParameters['cursor'];
        if (cursor == 'cursor-1') {
          return _json({
            'items': [
              _postJson(
                id: 'post-3',
                authorId: 'user-2',
                displayName: 'demo',
                initial: 'D',
                mealType: 'breakfast',
                totalCalories: 300,
                createdAt: 1797570000,
                photoCalories: [300],
              ),
            ],
            'nextCursor': null,
          }, 200);
        }
        return _json({
          'items': [
            _postJson(
              id: 'post-1',
              authorId: 'user-2',
              displayName: 'demo',
              initial: 'D',
              mealType: 'lunch',
              totalCalories: 620,
              createdAt: 1797577200,
              photoCalories: [300, 320],
              likeCount: 3,
            ),
            _postJson(
              id: 'post-2',
              authorId: 'user-3',
              displayName: 'third',
              initial: 'T',
              mealType: 'dinner',
              totalCalories: 480,
              createdAt: 1797573600,
              photoCalories: [480],
              likeCount: 1,
            ),
          ],
          'nextCursor': 'cursor-1',
        }, 200);
      }
      if (request.method == 'PUT' &&
          request.url.path == '/api/v1/posts/post-1/like') {
        liked = true;
        likeCount += 1;
        return _json({
          'likes': {'count': likeCount, 'likedByMe': liked},
        }, 200);
      }
      if (request.method == 'DELETE' &&
          request.url.path == '/api/v1/posts/post-1/like') {
        liked = false;
        likeCount -= 1;
        return _json({
          'likes': {'count': likeCount, 'likedByMe': liked},
        }, 200);
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final teamClient = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/v1/teams') {
        return _json({
          'teams': [_teamJson()],
        }, 200);
      }
      return _json({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final postApi = PostApi(client: postClient, baseUrl: () => 'http://test.local');
    final teamApi = TeamApi(client: teamClient, baseUrl: () => 'http://test.local');

    await tester.pumpWidget(_wrap(postApi, teamApi));
    await tester.pumpAndSettle();

    final listRequest = postRequests.firstWhere(
      (request) => request.method == 'GET' && request.url.path == '/api/v1/posts',
    );
    expect(listRequest.url.queryParameters['team'], 'true');
    expect(listRequest.url.queryParameters['limit'], '3');
    expect(listRequest.headers['authorization'], 'Bearer token-123');

    expect(find.byKey(const Key('feed-page')), findsOneWidget);
    expect(find.byKey(const Key('feed-vertical-pager')), findsOneWidget);
    expect(find.text('早餐小队'), findsWidgets);
    expect(find.text('demo'), findsOneWidget);
    expect(find.textContaining('午餐'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('feed-calories-post-1'))).data,
      '620',
    );
    expect(find.text('千卡'), findsOneWidget);
    expect(find.text('占今日预算 31%'), findsOneWidget);
    expect(find.byKey(const Key('feed-photo-slider-post-1')), findsOneWidget);
    expect(find.byKey(const Key('feed-macro-pills-post-1')), findsOneWidget);
    expect(find.textContaining('蛋白 '), findsOneWidget);
    expect(find.textContaining('碳水 '), findsOneWidget);
    expect(find.textContaining('脂肪 '), findsOneWidget);
    expect(find.byKey(const Key('feed-like-count-post-1')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('feed-like-count-post-1'))).data,
      '3',
    );

    final macroBefore = tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('feed-macro-protein-post-1')),
            matching: find.byType(Text),
          ),
        )
        .data;
    await tester.drag(
      find.byKey(const Key('feed-photo-pager-post-1')),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();
    final macroAfter = tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('feed-macro-protein-post-1')),
            matching: find.byType(Text),
          ),
        )
        .data;
    expect(macroAfter, isNot(equals(macroBefore)));

    await tester.tap(find.byKey(const Key('feed-like-button-post-1')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_rounded), findsWidgets);
    expect(
      tester.widget<Text>(find.byKey(const Key('feed-like-count-post-1'))).data,
      '4',
    );
    final likeRequest = postRequests.lastWhere(
      (request) => request.url.path == '/api/v1/posts/post-1/like',
    );
    expect(likeRequest.method, 'PUT');

    await tester.tap(find.byKey(const Key('feed-like-button-post-1')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('feed-like-count-post-1'))).data,
      '3',
    );
    expect(
      postRequests.lastWhere(
        (request) => request.url.path == '/api/v1/posts/post-1/like',
      ).method,
      'DELETE',
    );

    await tester.drag(
      find.byKey(const Key('feed-vertical-pager')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(find.text('third'), findsOneWidget);
    expect(find.textContaining('晚餐'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('feed-calories-post-2'))).data,
      '480',
    );
    expect(
      postRequests.where(
        (request) => request.url.queryParameters['cursor'] == 'cursor-1',
      ),
      hasLength(1),
    );
  });

  testWidgets('shows empty state when the user has no teams', (tester) async {
    _usePhoneViewport(tester);
    final postClient = MockClient((request) async {
      return _json({'items': <Object>[], 'nextCursor': null}, 200);
    });
    final teamClient = MockClient((request) async {
      return _json({'teams': <Object>[]}, 200);
    });
    final postApi = PostApi(client: postClient, baseUrl: () => 'http://test.local');
    final teamApi = TeamApi(client: teamClient, baseUrl: () => 'http://test.local');

    await tester.pumpWidget(_wrap(postApi, teamApi));
    await tester.pumpAndSettle();

    expect(find.text('加入或创建团队后查看团队照片流'), findsOneWidget);
    expect(find.byKey(const Key('feed-page')), findsOneWidget);
  });

  testWidgets(
    'keeps the current post when a new post is inserted at the top',
    (tester) async {
      _usePhoneViewport(tester);
      final refreshedPosts = Completer<http.Response>();
      var postRequestCount = 0;
      final postClient = MockClient((request) async {
        postRequestCount += 1;
        if (postRequestCount == 1) {
          return _json({
            'items': [
              for (final id in ['post-b', 'post-c'])
                _postJson(
                  id: id,
                  authorId: 'user-2',
                  displayName: id,
                  initial: 'D',
                  mealType: 'lunch',
                  totalCalories: 300,
                  createdAt: 1797577200,
                  photoCalories: [],
                ),
            ],
            'nextCursor': null,
          }, 200);
        }
        return refreshedPosts.future;
      });
      final teamClient = MockClient((request) async {
        return _json({
          'teams': [_teamJson()],
        }, 200);
      });
      final postApi = PostApi(
        client: postClient,
        baseUrl: () => 'http://test.local',
      );
      final teamApi = TeamApi(
        client: teamClient,
        baseUrl: () => 'http://test.local',
      );

      await postApi.listPosts(token: 'token-123', limit: 3, team: true);
      await tester.pumpWidget(_wrap(postApi, teamApi));
      await tester.pumpAndSettle();

      final pager = find.byKey(const Key('feed-vertical-pager'));
      final controller = tester.widget<PageView>(pager).controller!;
      expect(controller.page, 0);
      expect(find.text('post-b'), findsOneWidget);

      refreshedPosts.complete(
        _json({
          'items': [
            for (final id in ['post-a', 'post-b', 'post-c'])
              _postJson(
                id: id,
                authorId: 'user-2',
                displayName: id,
                initial: 'D',
                mealType: 'dinner',
                totalCalories: 350,
                createdAt: 1797580000,
                photoCalories: [],
              ),
          ],
          'nextCursor': null,
        }, 200),
      );
      await tester.pumpAndSettle();

      expect(controller.page, 1);
      expect(find.text('post-b'), findsOneWidget);
    },
  );
}
