import 'package:latlong2/latlong.dart';

class OfflinePlace {
  const OfflinePlace({
    required this.id,
    required this.name,
    required this.point,
    required this.country,
    required this.kind,
    this.population = 0,
    this.aliases = const [],
    this.detail,
  });

  factory OfflinePlace.fromRow(List<Object?> row) => OfflinePlace(
    id: row[0] as String,
    name: row[1] as String,
    point: LatLng((row[2] as num).toDouble(), (row[3] as num).toDouble()),
    country: row[4] as String,
    kind: row[5] as String,
    population: (row[6] as num).toInt(),
    aliases: (row[7] as List<Object?>).cast<String>(),
  );

  final String id;
  final String name;

  /// Where it is, for people: "Davao City, Davao Region". Online results
  /// have it; offline ones fall back to the country.
  final String? detail;
  final LatLng point;
  final String country;
  final String kind;
  final int population;
  final List<String> aliases;

  String get countryName => countryNames[country] ?? country;
  String get category => categoryForKind(kind);

  /// The line under its name: what it is, and where.
  String get subtitle => '$category · ${detail ?? countryName}';
}

String categoryForKind(String kind) => kind.startsWith('PPL')
    ? 'Settlement'
    : switch (kind) {
        'ADM1' || 'PCLI' => 'Region',
        'AIRP' => 'Airport',
        'MUS' => 'Museum',
        'TMPL' => 'Temple',
        'HSP' => 'Hospital',
        'CMP' => 'Campsite',
        'MKT' => 'Market',
        'RSTN' => 'Railway station',
        'BCH' => 'Beach',
        'ISL' || 'ISLS' => 'Island',
        'MT' || 'MTS' || 'PK' || 'PKS' || 'VLC' => 'Mountain',
        'LK' || 'STM' || 'WTRF' => 'Water',
        'PRK' || 'NPK' => 'Park',
        'ADM2' => 'Province',
        'POI' => 'Landmark',
        'ROAD' => 'Street',
        'LAND' => 'Nature',
        _ => 'Place',
      };
const countryNames = {
  'BN': 'Brunei',
  'KH': 'Cambodia',
  'ID': 'Indonesia',
  'LA': 'Laos',
  'MY': 'Malaysia',
  'MM': 'Myanmar',
  'PH': 'Philippines',
  'SG': 'Singapore',
  'TH': 'Thailand',
  'TL': 'Timor-Leste',
  'VN': 'Vietnam',
};
