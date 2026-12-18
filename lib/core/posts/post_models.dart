String _requireString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Missing or invalid string: $key');
  }
  return value;
}

int _requireInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw FormatException('Missing or invalid int: $key');
  }
  return value.toInt();
}

Map<String, dynamic> _requireObject(Object? value, String label) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Missing or invalid object: $label');
  }
  return value;
}

class UploadedPhoto {
  const UploadedPhoto({
    required this.id,
    required this.r2Key,
    required this.contentType,
    required this.sizeBytes,
  });

  final String id;
  final String r2Key;
  final String contentType;
  final int sizeBytes;

  factory UploadedPhoto.fromJson(Map<String, dynamic> json) {
    return UploadedPhoto(
      id: _requireString(json, 'id'),
      r2Key: _requireString(json, 'r2Key'),
      contentType: _requireString(json, 'contentType'),
      sizeBytes: _requireInt(json, 'sizeBytes'),
    );
  }
}

class CreatePostPhotoInput {
  const CreatePostPhotoInput({
    required this.r2Key,
    required this.totalCalories,
  });

  final String r2Key;
  final int totalCalories;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'r2Key': r2Key,
      'totalCalories': totalCalories,
    };
  }
}

class PostLikes {
  const PostLikes({required this.count, required this.likedByMe});

  final int count;
  final bool likedByMe;

  factory PostLikes.fromJson(Map<String, dynamic> json) {
    return PostLikes(
      count: _requireInt(json, 'count'),
      likedByMe: json['likedByMe'] == true,
    );
  }
}

class AuthorAvatar {
  const AuthorAvatar({required this.initial, required this.bgColor});

  final String initial;
  final String bgColor;

  factory AuthorAvatar.fromJson(Map<String, dynamic> json) {
    return AuthorAvatar(
      initial: _requireString(json, 'initial'),
      bgColor: _requireString(json, 'bgColor'),
    );
  }
}

class PostAuthor {
  const PostAuthor({
    required this.id,
    required this.displayName,
    required this.avatar,
  });

  final String id;
  final String? displayName;
  final AuthorAvatar avatar;

  factory PostAuthor.fromJson(Map<String, dynamic> json) {
    final displayName = json['displayName'];
    return PostAuthor(
      id: _requireString(json, 'id'),
      displayName: displayName is String ? displayName : null,
      avatar: AuthorAvatar.fromJson(_requireObject(json['avatar'], 'avatar')),
    );
  }
}

class LlmFoodResult {
  const LlmFoodResult({required this.name, required this.calories});

  final String name;
  final int calories;

  factory LlmFoodResult.fromJson(Map<String, dynamic> json) {
    return LlmFoodResult(
      name: _requireString(json, 'name'),
      calories: _requireInt(json, 'calories'),
    );
  }
}

class PostPhoto {
  const PostPhoto({
    required this.id,
    required this.r2Key,
    required this.position,
    required this.totalCalories,
    required this.caloriesSource,
    required this.llmResults,
    required this.contentUrl,
  });

  final String id;
  final String r2Key;
  final int position;
  final int totalCalories;
  final String caloriesSource;
  final List<LlmFoodResult> llmResults;
  final String contentUrl;

  factory PostPhoto.fromJson(Map<String, dynamic> json) {
    final rawResults = json['llmResults'];
    final llmResults = <LlmFoodResult>[];
    if (rawResults is List) {
      for (final item in rawResults) {
        llmResults.add(
          LlmFoodResult.fromJson(_requireObject(item, 'llmResults[]')),
        );
      }
    }
    return PostPhoto(
      id: _requireString(json, 'id'),
      r2Key: _requireString(json, 'r2Key'),
      position: _requireInt(json, 'position'),
      totalCalories: _requireInt(json, 'totalCalories'),
      caloriesSource: _requireString(json, 'caloriesSource'),
      llmResults: llmResults,
      contentUrl: _requireString(json, 'contentUrl'),
    );
  }
}

class PostListResponse {
  const PostListResponse({required this.items, required this.nextCursor});

  final List<Post> items;
  final String? nextCursor;

  factory PostListResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing or invalid list: items');
    }
    final items = rawItems
        .map((item) => Post.fromJson(_requireObject(item, 'items[]')))
        .toList();
    final cursor = json['nextCursor'];
    return PostListResponse(
      items: items,
      nextCursor: cursor is String ? cursor : null,
    );
  }
}

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.createdAt,
    required this.mealType,
    required this.totalCalories,
    required this.photos,
    required this.likes,
  });

  final String id;
  final PostAuthor author;
  final int createdAt;
  final String? mealType;
  final int totalCalories;
  final List<PostPhoto> photos;
  final PostLikes likes;

  factory Post.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'];
    if (rawPhotos is! List) {
      throw const FormatException('Missing or invalid list: photos');
    }
    final photos = rawPhotos
        .map((item) => PostPhoto.fromJson(_requireObject(item, 'photos[]')))
        .toList();
    final mealType = json['mealType'];
    return Post(
      id: _requireString(json, 'id'),
      author: PostAuthor.fromJson(_requireObject(json['author'], 'author')),
      createdAt: _requireInt(json, 'createdAt'),
      mealType: mealType is String ? mealType : null,
      totalCalories: _requireInt(json, 'totalCalories'),
      photos: photos,
      likes: PostLikes.fromJson(_requireObject(json['likes'], 'likes')),
    );
  }
}
