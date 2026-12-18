import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import '../model/captured_photo.dart';
import 'capture_media_source.dart';

class NativeCaptureMediaSource extends CaptureMediaSource
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _initializing = false;
  bool _disposed = false;
  bool _started = false;
  String? _errorMessage;

  @override
  bool get isFilePickerPlatform => false;

  @override
  bool get isReady => _controller?.value.isInitialized ?? false;

  @override
  bool get isInitializing => _initializing;

  @override
  String? get errorMessage => _errorMessage;

  @override
  Future<void> initialize() async {
    if (_disposed || _initializing || _controller != null) {
      return;
    }
    _initializing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _errorMessage = '设备上没有可用的相机';
        return;
      }
      var selected = cameras.first;
      for (final camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.back) {
          selected = camera;
          break;
        }
      }
      final controller = CameraController(
        selected,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (_disposed) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      if (!_started) {
        _started = true;
        WidgetsBinding.instance.addObserver(this);
      }
    } on CameraException catch (error) {
      _errorMessage = _messageForCameraError(error.code);
    } on Object {
      _errorMessage = '无法启动相机，请检查权限后重试';
    } finally {
      _initializing = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  String _messageForCameraError(String code) {
    switch (code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
      case 'CameraAccessRestricted':
        return '需要相机权限才能拍摄，请在系统设置中允许访问相机';
      default:
        return '相机启动失败，请重试（$code）';
    }
  }

  @override
  Widget? buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return null;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final active = _controller;
        if (active == null || !active.value.isInitialized) {
          return const SizedBox.shrink();
        }
        final isLandscape =
            MediaQuery.orientationOf(context) == Orientation.landscape;
        final previewRatio = isLandscape
            ? active.value.aspectRatio
            : 1 / active.value.aspectRatio;
        var width = constraints.maxWidth;
        var height = width / previewRatio;
        if (height < constraints.maxHeight) {
          height = constraints.maxHeight;
          width = height * previewRatio;
        }
        return ClipRect(
          child: OverflowBox(
            minWidth: width,
            maxWidth: width,
            minHeight: height,
            maxHeight: height,
            child: SizedBox(
              width: width,
              height: height,
              child: CameraPreview(active),
            ),
          ),
        );
      },
    );
  }

  @override
  Future<CapturedPhoto?> takePhoto() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw StateError('相机尚未就绪');
    }
    if (controller.value.isTakingPicture) {
      return null;
    }
    final file = await controller.takePicture();
    final bytes = await file.readAsBytes();
    final contentType =
        photoContentTypeFromName(file.name) ?? 'image/jpeg';
    return CapturedPhoto(
      id: newCapturedPhotoId(),
      bytes: bytes,
      contentType: contentType,
      name: file.name,
    );
  }

  @override
  Future<List<CapturedPhoto>> pickPhotos() async => const <CapturedPhoto>[];

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller = null;
      unawaited(controller.dispose());
      notifyListeners();
    } else if (state == AppLifecycleState.resumed) {
      unawaited(initialize());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_started) {
      WidgetsBinding.instance.removeObserver(this);
    }
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }
}

CaptureMediaSource createCaptureMediaSource() => NativeCaptureMediaSource();
