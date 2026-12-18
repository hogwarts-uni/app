import 'dart:convert';
import 'dart:typed_data';

import 'package:asfaloth/core/network/api_exception.dart';
import 'package:asfaloth/core/posts/post_api.dart';
import 'package:asfaloth/core/posts/post_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object payload, int status) {
  return http.Response(
    jsonEncode(payload),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  setUp(() {
    PostApi.clearCachedPosts();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('uploadPhoto sends raw bytes and bearer token', () async {
    late http.Request captured;
    final bytes = Uint8List.fromList(<int>[1, 2, 3, 4]);
    final client = MockClient((request) async {
      captured = request;
      return _json({
        'id': 'photo-1',
        'r2Key': 'photos/user-1/photo-1.jpg',
        'contentType': 'image/jpeg',
        'sizeBytes': 4,
      }, 201);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://localhost:5173');

    final uploaded = await api.uploadPhoto(
      token: 'token-123',
      bytes: bytes,
      contentType: 'image/jpeg',
    );

    expect(captured.method, 'POST');
    expect(captured.url.toString(), 'http://localhost:5173/api/v1/uploads/photos');
    expect(captured.headers['authorization'], 'Bearer token-123');
    expect(captured.headers['content-type'], 'image/jpeg');
    expect(captured.bodyBytes, bytes);
    expect(uploaded.r2Key, 'photos/user-1/photo-1.jpg');
  });

  test('createPost sends mealType and per-photo calories', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return _json({
        'id': 'post-1',
        'author': {
          'id': 'user-1',
          'displayName': null,
          'avatar': {'initial': 'L', 'bgColor': '#F0ABFC'},
        },
        'createdAt': 1797567600,
        'mealType': 'lunch',
        'totalCalories': 620,
        'photos': [
          {
            'id': 'photo-1',
            'r2Key': 'photos/user-1/photo-1.jpg',
            'position': 0,
            'totalCalories': 420,
            'caloriesSource': 'manual',
            'llmResults': [],
            'contentUrl': 'https://cdn-asfaloth.ebichu.cc/photos/user-1/photo-1.jpg',
          },
          {
            'id': 'photo-2',
            'r2Key': 'photos/user-1/photo-2.jpg',
            'position': 1,
            'totalCalories': 200,
            'caloriesSource': 'manual',
            'llmResults': [],
            'contentUrl': 'https://cdn-asfaloth.ebichu.cc/photos/user-1/photo-2.jpg',
          },
        ],
        'likes': {'count': 0, 'likedByMe': false},
      }, 201);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://localhost:5173');

    final post = await api.createPost(
      token: 'token-123',
      mealType: 'lunch',
      photos: const [
        CreatePostPhotoInput(r2Key: 'photos/user-1/photo-1.jpg', totalCalories: 420),
        CreatePostPhotoInput(r2Key: 'photos/user-1/photo-2.jpg', totalCalories: 200),
      ],
    );

    expect(captured.url.toString(), 'http://localhost:5173/api/v1/posts');
    expect(captured.headers['authorization'], 'Bearer token-123');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['mealType'], 'lunch');
    expect(body['photos'], [
      {'r2Key': 'photos/user-1/photo-1.jpg', 'totalCalories': 420},
      {'r2Key': 'photos/user-1/photo-2.jpg', 'totalCalories': 200},
    ]);
    expect(post.id, 'post-1');
    expect(post.totalCalories, 620);
    expect(post.photos.length, 2);
    expect(post.author.avatar.initial, 'L');
    expect(post.likes.likedByMe, false);
  });

  test('listPosts sends mine/date filters and parses nextCursor', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return _json({
        'items': [
          {
            'id': 'post-2',
            'author': {
              'id': 'user-1',
              'displayName': null,
              'avatar': {'initial': 'L', 'bgColor': '#F0ABFC'},
            },
            'createdAt': 1797567600,
            'mealType': 'lunch',
            'totalCalories': 420,
            'photos': [
              {
                'id': 'photo-1',
                'r2Key': 'photos/user-1/photo-1.jpg',
                'position': 0,
                'totalCalories': 420,
                'caloriesSource': 'manual',
                'llmResults': [],
                'contentUrl':
                    'https://cdn-asfaloth.ebichu.cc/photos/user-1/photo-1.jpg',
              },
            ],
            'likes': {'count': 0, 'likedByMe': false},
          },
        ],
        'nextCursor': 'cursor-2',
      }, 200);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://localhost:5173');

    final page = await api.listPosts(
      token: 'token-123',
      limit: 3,
      cursor: 'cursor-1',
      mine: true,
      team: true,
      from: 1797500000,
      to: 1797600000,
    );

    expect(captured.method, 'GET');
    expect(captured.url.path, '/api/v1/posts');
    expect(captured.url.queryParameters, {
      'limit': '3',
      'cursor': 'cursor-1',
      'mine': 'true',
      'team': 'true',
      'from': '1797500000',
      'to': '1797600000',
    });
    expect(captured.headers['authorization'], 'Bearer token-123');
    expect(page.items, hasLength(1));
    expect(page.items.first.id, 'post-2');
    expect(page.nextCursor, 'cursor-2');
  });

  test(
    'caches only the first home recent and team post pages per session',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests += 1;
        return _json({'items': <Object>[], 'nextCursor': null}, 200);
      });
      final api = PostApi(
        client: client,
        baseUrl: () => 'http://localhost:5173',
      );
      final sharedApi = PostApi(
        client: MockClient((request) async => _json({}, 500)),
        baseUrl: () => 'http://localhost:5173',
      );

      await api.listPosts(token: 'home-token', limit: 2, mine: true);
      await api.listPosts(token: 'team-token', limit: 3, team: true);

      expect(
        sharedApi
            .cachedPosts(token: 'home-token', limit: 2, mine: true)
            ?.items,
        isEmpty,
      );
      expect(
        sharedApi
            .cachedPosts(token: 'team-token', limit: 3, team: true)
            ?.items,
        isEmpty,
      );
      expect(
        sharedApi.cachedPosts(token: 'other-token', limit: 2, mine: true),
        isNull,
      );
      expect(
        sharedApi.cachedPosts(token: 'home-token', limit: 20, team: true),
        isNull,
      );
      expect(requests, 2);

      PostApi.clearCachedPosts(token: 'home-token');
      expect(
        sharedApi.cachedPosts(token: 'home-token', limit: 2, mine: true),
        isNull,
      );
      expect(
        sharedApi.cachedPosts(token: 'team-token', limit: 3, team: true),
        isNotNull,
      );
    },
  );

  test(
    'restores persisted recent posts for the same account after restart',
    () async {
      final payload = {
        'items': [
          {
            'id': 'offline-post',
            'author': {
              'id': 'user-1',
              'displayName': null,
              'avatar': {'initial': 'L', 'bgColor': '#F0ABFC'},
            },
            'createdAt': 1797567600,
            'mealType': 'lunch',
            'totalCalories': 120,
            'photos': <Object>[],
            'likes': {'count': 0, 'likedByMe': false},
          },
        ],
        'nextCursor': 'offline-cursor',
      };
      final api = PostApi(
        client: MockClient((request) async => _json(payload, 200)),
        baseUrl: () => 'http://localhost:5173',
      );
      await api.listPosts(
        token: 'first-session',
        cacheScope: 'user-1',
        limit: 2,
        mine: true,
      );
      await api.listPosts(
        token: 'first-session',
        cacheScope: 'user-1',
        limit: 3,
        team: true,
      );

      final restartedApi = PostApi(
        client: MockClient((request) async {
          throw http.ClientException('Offline', request.url);
        }),
        baseUrl: () => 'http://localhost:5173',
      );
      final restored = await restartedApi.restoreCachedPosts(
        token: 'restored-session',
        cacheScope: 'user-1',
        limit: 2,
        mine: true,
      );
      final restoredTeam = await restartedApi.restoreCachedPosts(
        token: 'restored-session',
        cacheScope: 'user-1',
        limit: 3,
        team: true,
      );
      final otherAccount = await restartedApi.restoreCachedPosts(
        token: 'other-session',
        cacheScope: 'user-2',
        limit: 2,
        mine: true,
      );

      expect(restored?.items.single.id, 'offline-post');
      expect(restoredTeam?.items.single.id, 'offline-post');
      expect(restored?.nextCursor, 'offline-cursor');
      expect(otherAccount, isNull);
    },
  );

  test('setLike uses PUT/DELETE and parses likes', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'PUT') {
        return _json({
          'likes': {'count': 2, 'likedByMe': true},
        }, 200);
      }
      return _json({
        'likes': {'count': 1, 'likedByMe': false},
      }, 200);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://localhost:5173');

    final liked = await api.setLike(
      token: 'token-123',
      postId: 'post-2',
      liked: true,
    );
    expect(requests.last.method, 'PUT');
    expect(requests.last.url.path, '/api/v1/posts/post-2/like');
    expect(requests.last.headers['authorization'], 'Bearer token-123');
    expect(liked.count, 2);
    expect(liked.likedByMe, isTrue);

    final unliked = await api.setLike(
      token: 'token-123',
      postId: 'post-2',
      liked: false,
    );
    expect(requests.last.method, 'DELETE');
    expect(unliked.count, 1);
    expect(unliked.likedByMe, isFalse);
  });

  test('maps photo API errors to readable messages', () async {
    final client = MockClient((request) async {
      return _json({'error': 'Photo exceeds the 10 MiB limit', 'code': 'payload-too-large'}, 413);
    });
    final api = PostApi(client: client, baseUrl: () => 'http://localhost:5173');

    await expectLater(
      api.uploadPhoto(
        token: 'token-123',
        bytes: Uint8List(0),
        contentType: 'image/jpeg',
      ),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 413)
            .having((error) => error.code, 'code', 'payload-too-large')
            .having((error) => error.displayMessage, 'displayMessage', '单张照片不能超过 10 MB'),
      ),
    );
  });
}
