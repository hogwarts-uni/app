import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'post_models.dart';

class PostListCacheStore {
  const PostListCacheStore();

  Future<PostListResponse?> read({
    required String cacheScope,
    required String baseUrl,
    required int limit,
    required bool mine,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(
      _key(
        cacheScope: cacheScope,
        baseUrl: baseUrl,
        limit: limit,
        mine: mine,
      ),
    );
    if (raw == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Cached post page is not an object');
      }
      return PostListResponse.fromJson(decoded);
    } on FormatException {
      await preferences.remove(
        _key(
          cacheScope: cacheScope,
          baseUrl: baseUrl,
          limit: limit,
          mine: mine,
        ),
      );
      return null;
    }
  }

  Future<void> write({
    required String cacheScope,
    required String baseUrl,
    required int limit,
    required bool mine,
    required String payload,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final stored = await preferences.setString(
      _key(
        cacheScope: cacheScope,
        baseUrl: baseUrl,
        limit: limit,
        mine: mine,
      ),
      payload,
    );
    if (!stored) {
      throw StateError('The post cache could not be saved');
    }
  }

  String _key({
    required String cacheScope,
    required String baseUrl,
    required int limit,
    required bool mine,
  }) {
    final scope = Uri.encodeComponent(cacheScope);
    final environment = Uri.encodeComponent(baseUrl);
    final feed = mine ? 'mine' : 'team';
    return 'asfaloth.posts.$scope.$environment.$feed.$limit';
  }
}
