import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../designsystem/asfaloth_theme.dart';
import 'post_models.dart';

Future<void> precachePostImages(
  BuildContext context,
  Iterable<Post> posts,
  String? token,
) async {
  final headers = token == null || token.isEmpty
      ? null
      : <String, String>{'Authorization': 'Bearer $token'};
  final photos = posts.expand((post) => post.photos).toList();
  for (var start = 0; start < photos.length; start += 3) {
    if (!context.mounted) {
      return;
    }
    final end = (start + 3).clamp(0, photos.length).toInt();
    await Future.wait<void>(
      photos
          .sublist(start, end)
          .map(
            (photo) => precacheImage(
              CachedNetworkImageProvider(
                photo.contentUrl,
                headers: headers,
              ),
              context,
              onError: (Object _, StackTrace? _) {
                debugPrint('A post photo could not be cached for offline use.');
              },
            ),
          ),
    );
  }
}

/// Renders a post photo URL with the bearer header needed by the local backend.
class PostPhotoImage extends StatelessWidget {
  const PostPhotoImage({
    super.key,
    required this.photo,
    required this.token,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final PostPhoto photo;
  final String? token;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final headers = token == null || token!.isEmpty
        ? null
        : <String, String>{'Authorization': 'Bearer $token'};
    return CachedNetworkImage(
      imageUrl: photo.contentUrl,
      fit: fit,
      width: width,
      height: height,
      httpHeaders: headers,
      useOldImageOnUrlChange: true,
      filterQuality: FilterQuality.medium,
      errorWidget: (context, url, error) => ColoredBox(
        color: AsfalothColors.surfaceHigh,
        child: Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: AsfalothColors.textSecondary,
            size: width != null && width! < 60 ? 18 : 26,
          ),
        ),
      ),
    );
  }
}
