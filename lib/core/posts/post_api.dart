import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../network/api_exception.dart';
import 'post_models.dart';

class PostApi {
  PostApi({http.Client? client, String Function()? baseUrl})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _baseUrl = baseUrl ?? (() => AppConfig.apiBaseUrl);

  final http.Client _client;
  final bool _ownsClient;
  final String Function() _baseUrl;

  String get _base => _baseUrl().replaceFirst(RegExp(r'/+$'), '');

  Uri _uri(String path) => Uri.parse('$_base$path');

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
      return Post.fromJson(_decodeObject(response));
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
      return PostListResponse.fromJson(_decodeObject(response));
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
      return PostLikes.fromJson(likes);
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
