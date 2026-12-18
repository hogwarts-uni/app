import 'dart:convert';
import 'dart:typed_data';

import 'package:asfaloth/feature/capture/media/capture_media_source.dart';
import 'package:asfaloth/feature/capture/model/captured_photo.dart';
import 'package:flutter/widgets.dart';

const String _testPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAE0lEQVR4nGP4HyD3/3+AHAOUBgBBJAezuMu//QAAAABJRU5ErkJggg==';

Uint8List testPngBytes() => base64Decode(_testPngBase64);

CapturedPhoto testPhoto(String id) {
  return CapturedPhoto(
    id: id,
    bytes: testPngBytes(),
    contentType: 'image/png',
    name: '$id.png',
  );
}

class FakeCaptureMediaSource extends CaptureMediaSource {
  FakeCaptureMediaSource({
    this.isFilePickerPlatform = false,
    List<CapturedPhoto>? takeQueue,
    List<CapturedPhoto>? pickQueue,
    this.failTake = false,
    this.failPick = false,
  })  : _takeQueue = <CapturedPhoto>[...?takeQueue],
        _pickQueue = <CapturedPhoto>[...?pickQueue];

  @override
  final bool isFilePickerPlatform;

  final List<CapturedPhoto> _takeQueue;
  final List<CapturedPhoto> _pickQueue;
  final bool failTake;
  final bool failPick;

  bool _ready = false;
  bool _initializing = false;
  int takeCalls = 0;
  int pickCalls = 0;

  @override
  bool get isReady => _ready;

  @override
  bool get isInitializing => _initializing;

  @override
  String? get errorMessage => null;

  @override
  Widget? buildPreview() {
    if (isFilePickerPlatform || !_ready) {
      return null;
    }
    return const ColoredBox(color: Color(0xFF222222));
  }

  @override
  Future<void> initialize() async {
    if (_ready || _initializing) {
      return;
    }
    _initializing = true;
    notifyListeners();
    await Future<void>.delayed(Duration.zero);
    _initializing = false;
    _ready = true;
    notifyListeners();
  }

  @override
  Future<CapturedPhoto?> takePhoto() async {
    takeCalls += 1;
    if (failTake) {
      throw Exception('camera failed');
    }
    if (_takeQueue.isNotEmpty) {
      return _takeQueue.removeAt(0);
    }
    return testPhoto('captured-$takeCalls');
  }

  @override
  Future<List<CapturedPhoto>> pickPhotos() async {
    pickCalls += 1;
    if (failPick) {
      throw const FormatException('仅支持 JPEG / PNG / WebP 图片');
    }
    return <CapturedPhoto>[..._pickQueue];
  }
}
