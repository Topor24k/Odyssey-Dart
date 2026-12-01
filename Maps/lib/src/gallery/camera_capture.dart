import 'camera_capture_stub.dart'
    if (dart.library.js_interop) 'camera_capture_web.dart'
    as impl;

/// Captures a photo from the device/laptop camera (or file picker fallback on
/// web) and returns a `data:image/jpeg;base64,...` data URL, or `null` if the
/// user cancels or camera capture is unavailable.
Future<String?> captureCameraPhotoDataUrl() => impl.captureCameraPhotoDataUrl();
