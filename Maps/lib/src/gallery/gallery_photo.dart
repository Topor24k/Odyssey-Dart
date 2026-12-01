import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

enum LocationPrivacy { exact, approx1km }

class GalleryPhoto {
  const GalleryPhoto({
    required this.id,
    required this.userId,
    required this.thumbUrl,
    required this.fullUrl,
    required this.lat,
    required this.lng,
    required this.takenAt,
    required this.country,
  });
  final String id, userId, thumbUrl, fullUrl, country;
  final double lat, lng;
  final DateTime takenAt;
  LatLng displayPoint(LocationPrivacy privacy) =>
      blurLocation(LatLng(lat, lng), privacy);
}

LatLng blurLocation(LatLng p, LocationPrivacy privacy) {
  if (privacy == LocationPrivacy.exact) return p;
  const latGrid = 1 / 111.32;
  final lat = (p.latitude / latGrid).round() * latGrid;
  final lngGrid = latGrid / math.cos(lat * math.pi / 180);
  return LatLng(lat, (p.longitude / lngGrid).round() * lngGrid);
}

abstract class GalleryPhotoRepository {
  Future<List<GalleryPhoto>> load();
}

class MockGalleryPhotoRepository implements GalleryPhotoRepository {
  const MockGalleryPhotoRepository([this.photos = const []]);
  final List<GalleryPhoto> photos;
  @override
  Future<List<GalleryPhoto>> load() async => List.unmodifiable(photos);
}

class PhotoCluster {
  const PhotoCluster(this.point, this.photos);
  final LatLng point;
  final List<GalleryPhoto> photos;
}

List<PhotoCluster> clusterPhotos(
  List<GalleryPhoto> photos,
  double zoom,
  LocationPrivacy privacy,
) {
  final groups = <(int, int), List<(GalleryPhoto, LatLng)>>{};
  final world = 256 * math.pow(2, zoom);
  for (final photo in photos) {
    final p = photo.displayPoint(privacy);
    final x = (p.longitude + 180) / 360 * world;
    final sin = math.sin(p.latitude * math.pi / 180).clamp(-.9999, .9999);
    final y = (.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * world;
    (groups[((x / 64).floor(), (y / 64).floor())] ??= []).add((photo, p));
  }
  return [
    for (final group in groups.values)
      PhotoCluster(
        LatLng(
          group.map((r) => r.$2.latitude).reduce((a, b) => a + b) /
              group.length,
          group.map((r) => r.$2.longitude).reduce((a, b) => a + b) /
              group.length,
        ),
        List.unmodifiable(group.map((r) => r.$1)),
      ),
  ];
}
