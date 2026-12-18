import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../model/captured_photo.dart';
import 'capture_media_source.dart';

class WebCaptureMediaSource extends CaptureMediaSource {
  Completer<List<CapturedPhoto>>? _activePicker;

  @override
  bool get isFilePickerPlatform => true;

  @override
  bool get isReady => false;

  @override
  bool get isInitializing => false;

  @override
  String? get errorMessage => null;

  @override
  Widget? buildPreview() => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<CapturedPhoto?> takePhoto() async => null;

  @override
  Future<List<CapturedPhoto>> pickPhotos() {
    final active = _activePicker;
    if (active != null) {
      return active.future;
    }
    final completer = Completer<List<CapturedPhoto>>();
    _activePicker = completer;
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/jpeg,image/png,image/webp'
      ..multiple = true;
    input.style.display = 'none';
    web.document.body?.append(input);

    void cleanup() {
      input.remove();
      if (identical(_activePicker, completer)) {
        _activePicker = null;
      }
    }

    void finish(List<CapturedPhoto> photos) {
      if (!completer.isCompleted) {
        completer.complete(photos);
      }
      cleanup();
    }

    void finishError(Object error, StackTrace stackTrace) {
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
      cleanup();
    }

    void onChange(web.Event _) {
      unawaited(
        _readFiles(input).then(
          finish,
          onError: finishError,
        ),
      );
    }

    void onCancel(web.Event _) {
      finish(const <CapturedPhoto>[]);
    }

    input.addEventListener('change', onChange.toJS);
    input.addEventListener('cancel', onCancel.toJS);
    input.click();
    return completer.future;
  }

  Future<List<CapturedPhoto>> _readFiles(web.HTMLInputElement input) async {
    final files = input.files;
    if (files == null) {
      return const <CapturedPhoto>[];
    }
    final photos = <CapturedPhoto>[];
    for (var index = 0; index < files.length; index += 1) {
      final file = files.item(index);
      if (file == null) {
        continue;
      }
      final contentType = _normalizeContentType(file.type, file.name);
      if (contentType == null) {
        throw const FormatException('仅支持 JPEG / PNG / WebP 图片');
      }
      final buffer = (await file.arrayBuffer().toDart).toDart;
      final bytes = Uint8List.view(buffer);
      if (bytes.isEmpty) {
        continue;
      }
      photos.add(
        CapturedPhoto(
          id: newCapturedPhotoId(),
          bytes: bytes,
          contentType: contentType,
          name: file.name,
        ),
      );
    }
    return photos;
  }

  String? _normalizeContentType(String type, String name) {
    final normalized = type.split(';').first.trim().toLowerCase();
    if (allowedPhotoContentTypes.contains(normalized)) {
      return normalized;
    }
    return photoContentTypeFromName(name);
  }
}

CaptureMediaSource createCaptureMediaSource() => WebCaptureMediaSource();
