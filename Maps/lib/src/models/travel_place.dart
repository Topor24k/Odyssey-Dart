import '../../config/map_config.dart';
import 'package:latlong2/latlong.dart';
import 'offline_place.dart';

class TravelPlace {
  TravelPlace.fromJson(Map<String, Object?> json)
    : place = OfflinePlace(
        id: json['id'] as String,
        name: json['name'] as String,
        point: LatLng(
          (json['lat'] as num).toDouble(),
          (json['lng'] as num).toDouble(),
        ),
        country: json['country'] as String,
        kind: json['kind'] as String,
      ),
      category = json['category'] as String;
  final OfflinePlace place;
  final String category;
  String get sourceUrl => '${MapConfig.geoNamesBase}/${place.id}/';
  String get typeLabel => switch (place.kind) {
    'AIRP' => 'Airport',
    'RSTN' => 'Railway station',
    'HSP' => 'Hospital',
    'CMP' => 'Campsite',
    'MKT' => 'Market',
    'BCH' => 'Beach',
    'MUS' => 'Museum',
    'TMPL' => 'Temple',
    'HSTS' => 'Historic site',
    'RUIN' => 'Ruins',
    'MNMT' => 'Monument',
    'CSTL' => 'Castle',
    'CAVE' => 'Cave',
    'PRK' || 'NPK' => 'Park',
    _ => category,
  };
}

const travelCategories = [
  'All',
  'Nature',
  'Culture',
  'Transport',
  'Health',
  'Camping',
  'Markets',
];
