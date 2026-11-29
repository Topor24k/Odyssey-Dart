import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Thrown when a photo can't be read, so it isn't uploaded as it is.
class UnreadablePhoto implements Exception {
  const UnreadablePhoto();

  @override
  String toString() => 'That photo couldn\'t be read. Try another one.';
}

/// The photo re-saved with no hidden details. Phones store where a photo
/// was taken (GPS), when, and on what device inside the file; shared
/// photos would give all that away — often someone's home. Runs off the
/// main thread so the app stays smooth.
Future<Uint8List> cleanPhoto(Uint8List bytes) =>
    compute(stripPhotoDetails, bytes);

/// Decodes the photo, turns it upright (the turn usually lives in those
/// hidden details), drops the details, and re-encodes it as a JPEG no wider
/// than 2048 pixels.
Uint8List stripPhotoDetails(Uint8List bytes) {
  var photo = img.decodeImage(bytes);
  if (photo == null) throw const UnreadablePhoto();
  photo = img.bakeOrientation(photo);
  if (photo.width > 2048 || photo.height > 2048) {
    photo = photo.width >= photo.height
        ? img.copyResize(photo, width: 2048)
        : img.copyResize(photo, height: 2048);
  }
  photo.exif = img.ExifData();
  photo.textData = null;
  return img.encodeJpg(photo, quality: 85);
}
