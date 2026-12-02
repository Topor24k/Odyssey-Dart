import 'dart:convert';

import 'package:image_picker/image_picker.dart';

/// Takes a photo with the phone's camera and returns it as a
/// `data:image/jpeg;base64,...` URL, sized like the web capture (longest side
/// 720 px, quality 82). Returns `null` if the user cancels or no camera is
/// available.
Future<String?> captureCameraPhotoDataUrl() async {
  try {
    final shot = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 82,
    );
    if (shot == null) return null;
    final bytes = await shot.readAsBytes();
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  } on Object {
    return null;
  }
}
