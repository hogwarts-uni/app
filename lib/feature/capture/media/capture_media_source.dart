import 'package:flutter/widgets.dart';

import '../model/captured_photo.dart';

/// Platform adapter for the capture tab's live preview/capture or file picker.
abstract class CaptureMediaSource extends ChangeNotifier {
  bool get isFilePickerPlatform;
  bool get isReady;
  bool get isInitializing;
  String? get errorMessage;

  /// Returns a widget for the live preview, or null when a placeholder should be shown.
  Widget? buildPreview();

  Future<void> initialize();

  /// Native camera capture. Returns null on platforms without camera preview.
  Future<CapturedPhoto?> takePhoto();

  /// Web file picker multi-select. Returns an empty list on native platforms.
  Future<List<CapturedPhoto>> pickPhotos();

  /// 是否支持长按录制。浏览器预览暂不支持。
  bool get supportsVideo => false;

  /// 开始录制；不支持的平台直接抛 [UnsupportedError]。
  Future<void> startVideoRecording() async {
    throw UnsupportedError('当前平台不支持录制视频');
  }

  /// 结束录制并返回视频；不支持的平台返回 null。
  Future<CapturedVideo?> stopVideoRecording() async => null;
}
