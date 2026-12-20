import 'dart:typed_data';

const int maxPhotosPerPost = 9;
const int maxPhotoBytes = 10 * 1024 * 1024;
const Set<String> allowedPhotoContentTypes = <String>{
  'image/jpeg',
  'image/png',
  'image/webp',
};

int _photoIdCounter = 0;

String newCapturedPhotoId() {
  _photoIdCounter += 1;
  return 'photo-${DateTime.now().microsecondsSinceEpoch}-$_photoIdCounter';
}

String? photoContentTypeFromName(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  return null;
}

class CapturedPhoto {
  const CapturedPhoto({
    required this.id,
    required this.bytes,
    required this.contentType,
    this.name,
  });

  final String id;
  final Uint8List bytes;
  final String contentType;
  final String? name;
}


/// 长按快门录下的小段视频。当前后端只有照片上传端点，视频仅保存在本机内存里。
class CapturedVideo {
  const CapturedVideo({
    required this.id,
    required this.bytes,
    required this.duration,
    this.name,
  });

  final String id;
  final Uint8List bytes;
  final Duration duration;
  final String? name;
}
