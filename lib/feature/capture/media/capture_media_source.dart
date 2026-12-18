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
}
