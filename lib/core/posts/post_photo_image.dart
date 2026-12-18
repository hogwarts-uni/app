import 'package:material_ui/material_ui.dart';

import '../designsystem/asfaloth_theme.dart';
import 'post_models.dart';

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
    return Image.network(
      photo.contentUrl,
      fit: fit,
      width: width,
      height: height,
      headers: headers,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) => ColoredBox(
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
