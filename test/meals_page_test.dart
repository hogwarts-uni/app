import 'dart:convert';

import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/auth/auth_controller.dart';
import 'package:asfaloth/core/auth/auth_models.dart';
import 'package:asfaloth/core/auth/auth_scope.dart';
import 'package:asfaloth/core/designsystem/asfaloth_theme.dart';
import 'package:asfaloth/core/posts/post_api.dart';
import 'package:asfaloth/core/posts/post_models.dart';
import 'package:asfaloth/feature/meals/model/meal_group.dart';
import 'package:asfaloth/feature/meals/model/meal_nutrition.dart';
import 'package:asfaloth/feature/meals/presentation/my_meals_page.dart';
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

Post _post(
  String id,
  DateTime createdAt, {
  String? mealType = 'lunch',
  int totalCalories = 420,
  int photoCount = 1,
}) {
  return Post(
    id: id,
    author: const PostAuthor(
      id: 'user-1',
      displayName: null,
      avatar: AuthorAvatar(initial: 'L', bgColor: '#F0ABFC'),
    ),
    createdAt: createdAt.millisecondsSinceEpoch ~/ 1000,
    mealType: mealType,
    totalCalories: totalCalories,
    photos: <PostPhoto>[
      for (var index = 0; index < photoCount; index += 1)
        PostPhoto(
          id: '$id-photo-$index',
          r2Key: 'photos/user-1/$id-photo-$index.jpg',
          position: index,
          totalCalories: totalCalories,
          caloriesSource: 'manual',
          llmResults: const <LlmFoodResult>[],
          contentUrl: 'http://test.local/photos/$id-photo-$index.jpg',
        ),
    ],
    likes: const PostLikes(count: 0, likedByMe: false),
  );
}

Map<String, dynamic> _postJson(
  String id,
  DateTime createdAt, {
  String? mealType = 'lunch',
  int totalCalories = 420,
  int photoCount = 1,
}) {
  return <String, dynamic>{
    'id': id,
    'author': <String, dynamic>{
      'id': 'user-1',
      'displayName': null,
      'avatar': <String, dynamic>{'initial': 'L', 'bgColor': '#F0ABFC'},
    },
    'createdAt': createdAt.millisecondsSinceEpoch ~/ 1000,
    'mealType': mealType,
    'totalCalories': totalCalories,
    'photos': <Map<String, dynamic>>[
      for (var index = 0; index < photoCount; index += 1)
        <String, dynamic>{
          'id': '$id-photo-$index',
          'r2Key': 'photos/user-1/$id-photo-$index.jpg',
          'position': index,
          'totalCalories': totalCalories ~/ photoCount,
          'caloriesSource': 'manual',
          'llmResults': <Object>[],
          'contentUrl': 'http://test.local/photos/$id-photo-$index.jpg',
        },
    ],
    'likes': <String, dynamic>{'count': 0, 'likedByMe': false},
  };
}

Widget _wrap(Widget child) {
  final controller = AuthController(
    AuthApi(baseUrl: () => 'http://test.local'),
    initialUser: _testUser,
    initialToken: 'token-123',
  );
  return AuthScope(
    controller: controller,
    child: MaterialApp(theme: AsfalothTheme.dark(), home: child),
  );
}

void _useCompactViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test('groups posts by local day and formats day labels', () {
    final now = DateTime(2026, 12, 18, 12);
    final posts = <Post>[
      _post('today-a', DateTime(2026, 12, 18, 8), totalCalories: 300),
      _post('today-b', DateTime(2026, 12, 18, 12), totalCalories: 500),
      _post('yesterday', DateTime(2026, 12, 17, 19), totalCalories: 650),
      _post('older', DateTime(2026, 12, 16, 9), totalCalories: 280),
    ];
    final groups = groupPostsByDay(posts);

    expect(groups, hasLength(3));
    expect(groups[0].date, DateTime(2026, 12, 18));
    expect(groups[0].posts.map((post) => post.id), ['today-b', 'today-a']);
    expect(groups[0].totalCalories, 800);
    expect(formatMealDayLabel(groups[0].date, now: now), '今天');
    expect(formatMealDayLabel(groups[1].date, now: now), '昨天');
    expect(formatMealDayLabel(groups[2].date, now: now), '12 月 16 日 周三');
  });

  test('sample nutrition differs per photo and reports daily percentages', () {
    final first = _post('p1', DateTime(2026, 12, 18, 8), photoCount: 2).photos;
    final second = _post('p2', DateTime(2026, 12, 18, 9), photoCount: 2).photos;
    final sampleA = sampleNutritionForPhoto(first[0]);
    final sampleB = sampleNutritionForPhoto(second[0]);

    expect(sampleA.metrics.map((metric) => metric.label), [
      '蛋白质',
      '碳水化合物',
      '脂肪',
      '膳食纤维',
    ]);
    expect(sampleA.metrics.every((metric) => metric.percent > 0), isTrue);
    expect(
      sampleA.metrics.map((metric) => metric.grams).toList(),
      isNot(equals(sampleB.metrics.map((metric) => metric.grams).toList())),
    );
  });

  testWidgets('loads 3 posts, groups days, and paginates on bottom scroll', (
    tester,
  ) async {
    _useCompactViewport(tester);
    final now = DateTime(2026, 12, 18, 12);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      final cursor = request.url.queryParameters['cursor'];
      if (cursor == 'cursor-1') {
        return _json({
          'items': [
            _postJson('post-4', DateTime(2026, 12, 15, 9), mealType: 'snack'),
          ],
          'nextCursor': null,
        }, 200);
      }
      return _json({
        'items': [
          _postJson(
            'post-1',
            DateTime(2026, 12, 18, 8),
            mealType: 'lunch',
            totalCalories: 620,
            photoCount: 2,
          ),
          _postJson(
            'post-2',
            DateTime(2026, 12, 17, 19),
            mealType: 'dinner',
            totalCalories: 480,
          ),
          _postJson(
            'post-3',
            DateTime(2026, 12, 16, 12),
            mealType: 'breakfast',
            totalCalories: 300,
          ),
        ],
        'nextCursor': 'cursor-1',
      }, 200);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(
      _wrap(
        MyMealsPage(
          postApi: api,
          now: () => now,
          autoPlayCarousels: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的三餐'), findsOneWidget);
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('昨天'), findsOneWidget);
    expect(find.textContaining('12 月 16 日'), findsOneWidget);
    expect(find.byKey(const Key('meal-card-post-1')), findsOneWidget);
    expect(find.text('620 千卡'), findsWidgets);
    expect(find.text('午餐'), findsWidgets);
    expect(find.text('晚餐'), findsWidgets);

    final firstRequest = requests.first;
    expect(firstRequest.url.path, '/api/v1/posts');
    expect(firstRequest.url.queryParameters, {
      'limit': '3',
      'mine': 'true',
    });
    expect(firstRequest.headers['authorization'], 'Bearer token-123');

    await tester.scrollUntilVisible(
      find.byKey(const Key('meal-card-post-3')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(
      find.byKey(const Key('meals-list')),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();

    final cursorRequest = requests.singleWhere(
      (request) => request.url.queryParameters['cursor'] == 'cursor-1',
    );
    expect(cursorRequest.url.queryParameters['limit'], '3');
    expect(cursorRequest.url.queryParameters['mine'], 'true');
    await tester.scrollUntilVisible(
      find.byKey(const Key('meal-card-post-4')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('meal-card-post-4')), findsOneWidget);
  });

  testWidgets('meal detail sheet switches nutrition when swiping photos and closes', (
    tester,
  ) async {
    _useCompactViewport(tester);
    final now = DateTime(2026, 12, 18, 12);
    final client = MockClient((request) async {
      return _json({
        'items': [
          _postJson(
            'post-1',
            DateTime(2026, 12, 18, 8),
            mealType: 'lunch',
            totalCalories: 620,
            photoCount: 2,
          ),
        ],
        'nextCursor': null,
      }, 200);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(
      _wrap(
        MyMealsPage(
          postApi: api,
          now: () => now,
          autoPlayCarousels: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('meal-card-post-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('meal-detail-sheet')), findsOneWidget);
    expect(find.byKey(const Key('nutrition-protein-percent')), findsOneWidget);

    final firstPercent = tester
        .widget<Text>(find.byKey(const Key('nutrition-protein-percent')))
        .data;
    await tester.drag(
      find.byKey(const Key('meal-detail-photo-pager')),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();
    final secondPercent = tester
        .widget<Text>(find.byKey(const Key('nutrition-protein-percent')))
        .data;
    expect(secondPercent, isNot(equals(firstPercent)));

    await tester.tap(find.byKey(const Key('close-meal-sheet')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('meal-detail-sheet')), findsNothing);
  });

  testWidgets('date picker sheet offers single day, range, and clear options', (
    tester,
  ) async {
    _useCompactViewport(tester);
    final now = DateTime(2026, 12, 18, 12);
    final client = MockClient((request) async {
      return _json({'items': <Object>[], 'nextCursor': null}, 200);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(
      _wrap(
        MyMealsPage(
          postApi: api,
          now: () => now,
          autoPlayCarousels: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('还没有饮食记录'), findsOneWidget);

    await tester.tap(find.byKey(const Key('meals-date-filter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('meals-filter-day')), findsOneWidget);
    expect(find.byKey(const Key('meals-filter-range')), findsOneWidget);
  });

  testWidgets('selecting one day sends from/to bounds and can be cleared', (
    tester,
  ) async {
    _useCompactViewport(tester);
    final now = DateTime(2026, 12, 18, 12);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return _json({'items': <Object>[], 'nextCursor': null}, 200);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://test.local');
    await tester.pumpWidget(
      _wrap(
        MyMealsPage(
          postApi: api,
          now: () => now,
          autoPlayCarousels: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests.first.url.queryParameters.containsKey('from'), isFalse);

    await tester.tap(find.byKey(const Key('meals-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('meals-filter-day')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final filtered = requests.last;
    final expectedFrom =
        DateTime(2026, 12, 18).millisecondsSinceEpoch ~/ 1000;
    final expectedTo = DateTime(2026, 12, 19).millisecondsSinceEpoch ~/ 1000;
    expect(filtered.url.queryParameters['from'], '$expectedFrom');
    expect(filtered.url.queryParameters['to'], '$expectedTo');
    expect(find.textContaining('2026 年 12 月 18 日'), findsOneWidget);

    await tester.tap(find.byKey(const Key('meals-clear-filter')));
    await tester.pumpAndSettle();
    expect(requests.last.url.queryParameters.containsKey('from'), isFalse);
    expect(requests.last.url.queryParameters.containsKey('to'), isFalse);
  });
}
