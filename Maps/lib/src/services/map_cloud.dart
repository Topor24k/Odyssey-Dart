import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

import '../gallery/gallery_photo.dart';
import '../models/map_pin.dart';

/// A recorded journey: its track points and which photos sit where on it.
class MapTrail {
  const MapTrail({
    required this.points,
    required this.photos,
    required this.savedAt,
  });

  final List<LatLng> points;

  /// Photo id → index of the nearest track point.
  final Map<String, int> photos;
  final DateTime savedAt;
}

/// Where the map keeps saved data beyond this device: pins, gallery
/// photos, visited countries and the journey trail.
///
/// The host app supplies one for the signed-in account (Odyssey uses
/// Supabase) through `MapAccount.signIn`. Without one, everything stays on
/// this device, as before. Every store keeps a device copy too, so the map
/// works offline and catches up when it can.
abstract class MapCloud {
  /// The signed-in account's cloud, or `null` for device-only.
  static MapCloud? current;

  Future<List<MapPin>> loadPins();

  /// Makes the saved pins exactly [pins].
  Future<void> savePins(List<MapPin> pins);

  /// Your photos, newest first. Their `userId` is `'me'`.
  Future<List<GalleryPhoto>> loadMyPhotos();

  /// Photos your friends shared, newest first.
  Future<List<GalleryPhoto>> loadFriendPhotos();

  /// Uploads a JPEG taken at [point] and returns the saved photo.
  Future<GalleryPhoto> addPhoto(
    Uint8List jpeg, {
    required LatLng point,
    required String country,
    required DateTime takenAt,
  });

  Future<void> deletePhoto(GalleryPhoto photo);

  Future<Set<String>> loadVisited();

  /// Makes the visited countries exactly [countries].
  Future<void> saveVisited(Set<String> countries);

  Future<MapTrail?> loadTrail();

  Future<void> saveTrail(MapTrail trail);
}
