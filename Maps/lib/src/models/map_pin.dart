import 'package:latlong2/latlong.dart';

class MapPin {
  const MapPin({
    required this.id,
    required this.name,
    required this.point,
    this.country = '',
    this.placeId,
  });

  factory MapPin.fromJson(Map<String, Object?> json) {
    final name = (json['name'] as String).trim();
    final id = json['id'] as String;
    if (id.isEmpty || name.isEmpty || name.length > 100) {
      throw const FormatException(
        'A pin needs an ID and a name of 1–100 characters',
      );
    }
    final lat = (json['lat'] as num).toDouble();
    final lng = (json['lng'] as num).toDouble();
    if (!lat.isFinite ||
        !lng.isFinite ||
        lat < -11 ||
        lat > 29 ||
        lng < 92 ||
        lng > 141) {
      throw const FormatException('Pin is outside Southeast Asia');
    }
    return MapPin(
      id: id,
      name: name,
      point: LatLng(lat, lng),
      country: json['country'] as String? ?? '',
      placeId: json['placeId'] as String?,
    );
  }

  final String id;
  final String name;
  final LatLng point;
  final String country;
  final String? placeId;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'lat': point.latitude,
    'lng': point.longitude,
    'country': country,
    'placeId': placeId,
  };
}
