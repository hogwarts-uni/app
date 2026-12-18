import 'capture_media_source.dart';
import 'capture_media_source_io.dart'
    if (dart.library.js_interop) 'capture_media_source_web.dart'
    as platform;

CaptureMediaSource createCaptureMediaSource() =>
    platform.createCaptureMediaSource();
