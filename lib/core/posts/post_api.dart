import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../network/api_exception.dart';
import 'post_models.dart';
import 'post_list_cache_store.dart';

class PostApi {
  PostApi({http.Client? client, String Function()? baseUrl})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _baseUrl = baseUrl ?? (() => AppConfig.apiBaseUrl);

  static const Duration _postListCacheDuration = Duration(minutes: 5);
  static final Map<_PostListCacheKey, _PostListCacheEntry> _postListCache =
      <_PostListCacheKey, _PostListCacheEntry>{};
  static const PostListCacheStore _persistentCache = PostListCacheStore();

  final http.Client _client;
  final bool _ownsClient;
  final String Function() _baseUrl;

  String get _base => _baseUrl().replaceFirst(RegExp(r'/+$'), '');

  Uri _uri(String path) => Uri.parse('$_base$path');

  PostListResponse? cachedPosts({
    required String token,
    required int limit,
    bool mine = false,
    bool team = false,
  }) {
    final key = _postListKey(
      token: token,
      limit: limit,
      mine: mine,
      team: team,
    );
    if (key == null) {
      return null;
    }
    final entry = _postListCache[key];
    if (entry == null) {
      return null;
    }
    if (DateTime.now().difference(entry.cachedAt) >= _postListCacheDuration) {
      _postListCache.remove(key);
      return null;
    }
    return entry.response;
  }

  Future<PostListResponse?> restoreCachedPosts({
    required String token,
    required String cacheScope,
    required int limit,
    bool mine = false,
    bool team = false,
  }) async {
    final cached = cachedPosts(
      token: token,
      limit: limit,
      mine: mine,
      team: team,
    );
    if (cached != null) {
      return cached;
    }
    final key = _postListKey(
      token: token,
      limit: limit,
      mine: mine,
      team: team,
    );
    if (key == null) {
      return null;
    }
    try {
      final page = await _persistentCache.read(
        cacheScope: cacheScope,
        baseUrl: _base,
        limit: limit,
        mine: mine,
      );
      if (page != null) {
        _postListCache[key] = _PostListCacheEntry(
          response: page,
          cachedAt: DateTime.now(),
        );
      }
      return page;
    } on Object catch (error, stackTrace) {
      _reportCacheError(error, stackTrace);
      return null;
    }
  }

  static void clearCachedPosts({String? token}) {
    if (token == null) {
      _postListCache.clear();
      return;
    }
    _postListCache.removeWhere((key, _) => key.token == token);
  }

  Future<UploadedPhoto> uploadPhoto({
    required String token,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final response = await _client.post(
      _uri('/api/v1/uploads/photos'),
      headers: <String, String>{
        'Accept': 'application/json',
        'Content-Type': contentType,
        'Authorization': 'Bearer $token',
      },
      body: bytes,
    );
    _throwIfError(response, 201);
    try {
      return UploadedPhoto.fromJson(_decodeObject(response));
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  Future<Post> createPost({
    required String token,
    required String? mealType,
    required List<CreatePostPhotoInput> photos,
  }) async {
    final body = <String, dynamic>{
      'mealType': ?mealType,
      'photos': photos.map((photo) => photo.toJson()).toList(),
    };
    final response = await _client.post(
      _uri('/api/v1/posts'),
      headers: <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );
    _throwIfError(response, 201);
    try {
      final post = Post.fromJson(_decodeObject(response));
      clearCachedPosts(token: token);
      return post;
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  Future<PostListResponse> listPosts({
    required String token,
    int limit = 20,
    String? cursor,
    bool mine = false,
    bool team = false,
    int? from,
    int? to,
    String? cacheScope,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (cursor != null) {
      query['cursor'] = cursor;
    }
    if (mine) {
      query['mine'] = 'true';
    }
    if (team) {
      query['team'] = 'true';
    }
    if (from != null) {
      query['from'] = '$from';
    }
    if (to != null) {
      query['to'] = '$to';
    }
    final response = await _client.get(
      _uri('/api/v1/posts').replace(queryParameters: query),
      headers: <String, String>{
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    _throwIfError(response, 200);
    try {
      final payload = _decodeObject(response);
      final page = PostListResponse.fromJson(payload);
      final key = _postListKey(
        token: token,
        limit: limit,
        mine: mine,
        team: team,
        cursor: cursor,
        from: from,
        to: to,
      );
      if (key != null) {
        _postListCache[key] = _PostListCacheEntry(
          response: page,
          cachedAt: DateTime.now(),
        );
        if (cacheScope != null) {
          try {
            await _persistentCache.write(
              cacheScope: cacheScope,
              baseUrl: _base,
              limit: limit,
              mine: mine,
              payload: jsonEncode(payload),
            );
          } on Object catch (error, stackTrace) {
            _reportCacheError(error, stackTrace);
          }
        }
      }
      return page;
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  Future<PostLikes> setLike({
    required String token,
    required String postId,
    required bool liked,
  }) async {
    final uri = _uri('/api/v1/posts/${Uri.encodeComponent(postId)}/like');
    final headers = <String, String>{
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
    final response = liked
        ? await _client.put(uri, headers: headers)
        : await _client.delete(uri, headers: headers);
    _throwIfError(response, 200);
    try {
      final payload = _decodeObject(response);
      final likes = payload['likes'];
      if (likes is! Map<String, dynamic>) {
        throw const FormatException('Missing or invalid object: likes');
      }
      clearCachedPosts(token: token);
      return PostLikes.fromJson(likes);
    } on FormatException catch (error) {
      throw ApiException(
        statusCode: response.statusCode,
        message: error.message,
        code: 'invalid-response',
      );
    }
  }

  void _reportCacheError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'post cache',
        context: ErrorDescription('while accessing the offline post cache'),
      ),
    );
  }

  _PostListCacheKey? _postListKey({
    required String token,
    required int limit,
    required bool mine,
    required bool team,
    String? cursor,
    int? from,
    int? to,
  }) {
    final isHomeRecent = limit == 2 && mine && !team;
    final isRecentTeam = limit == 3 && team && !mine;
    if (cursor != null ||
        from != null ||
        to != null ||
        (!isHomeRecent && !isRecentTeam)) {
      return null;
    }
    return _PostListCacheKey(
      baseUrl: _base,
      token: token,
      limit: limit,
      mine: mine,
      team: team,
    );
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

class _PostListCacheKey {
  const _PostListCacheKey({
    required this.baseUrl,
    required this.token,
    required this.limit,
    required this.mine,
    required this.team,
  });

  final String baseUrl;
  final String token;
  final int limit;
  final bool mine;
  final bool team;

  @override
  bool operator ==(Object other) =>
      other is _PostListCacheKey &&
      other.baseUrl == baseUrl &&
      other.token == token &&
      other.limit == limit &&
      other.mine == mine &&
      other.team == team;

  @override
  int get hashCode => Object.hash(baseUrl, token, limit, mine, team);
}

class _PostListCacheEntry {
  const _PostListCacheEntry({required this.response, required this.cachedAt});

  final PostListResponse response;
  final DateTime cachedAt;
}
