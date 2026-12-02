import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../config/map_config.dart';
import '../models/offline_place.dart';
import 'search_normalization.dart';

/// Place search that asks two online services at once, MapTiler and Photon
/// (both built on OpenStreetMap), and adds the offline GeoNames list. All
/// of it is ranked together: the best name match first, and within that,
/// what's near where you're looking.
class HybridGeocoder {
  HybridGeocoder({http.Client? client}) : _providedClient = client;
  final http.Client? _providedClient;
  http.Client? _openedClient;
  http.Client get client => _openedClient ??= _providedClient ?? http.Client();

  static const _timeout = Duration(seconds: 5);

  Future<List<OfflinePlace>> search(
    String text,
    List<OfflinePlace> local, {
    String? country,
    String? category,
    LatLng? near,
  }) async {
    var online = <OfflinePlace>[];
    if (MapConfig.networkEnabled) {
      // The services are asked without "near me": biased, they bury famous
      // places (Coron, Palawan) under nearby lookalikes. Nearness is used
      // below, only to order equally good matches.
      final answers = await Future.wait([
        _maptiler(text, country: country),
        _photon(text, country: country),
      ]);
      online = [...answers[0], ...answers[1]];
      if (category != null) {
        online = online.where((p) => p.category == category).toList();
      }
    }
    return rankPlaces(text, [...online, ...local], near: near);
  }

  Future<List<OfflinePlace>> _maptiler(String text, {String? country}) async {
    if (MapConfig.maptilerKey.isEmpty) return const [];
    try {
      final uri =
          Uri.parse(
            '${MapConfig.maptilerBase}/geocoding/${Uri.encodeComponent(text)}.json',
          ).replace(
            queryParameters: {
              'key': MapConfig.maptilerKey,
              'country':
                  country?.toLowerCase() ??
                  MapConfig.seaCountries.map((s) => s.toLowerCase()).join(','),
              'limit': '10',
              'language': 'en',
              'autocomplete': 'true',
              'fuzzyMatch': 'true',
              'bbox': '92,-11,141,29',
            },
          );
      final response = await client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return const [];
      return parseMaptiler(utf8.decode(response.bodyBytes), country: country);
    } on Object {
      return const []; // Photon and the offline list still answer.
    }
  }

  Future<List<OfflinePlace>> _photon(String text, {String? country}) async {
    try {
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': text,
        'limit': '10',
        'lang': 'en',
        'bbox': '92,-11.5,141.1,28.6',
      });
      final response = await client
          .get(uri, headers: const {'User-Agent': 'Odyssey (odyssey_map)'})
          .timeout(_timeout);
      if (response.statusCode != 200) return const [];
      return parsePhoton(utf8.decode(response.bodyBytes), country: country);
    } on Object {
      return const [];
    }
  }

  void close() => _openedClient?.close();
}

bool _inSea(LatLng p) =>
    p.latitude >= -11 &&
    p.latitude <= 29 &&
    p.longitude >= 92 &&
    p.longitude <= 141;

/// MapTiler's answer as places, with "Davao City, Philippines" kept as the
/// place's location line.
List<OfflinePlace> parseMaptiler(String body, {String? country}) {
  final Object? raw;
  try {
    raw = jsonDecode(body);
  } on FormatException {
    return const [];
  }
  final features = raw is Map ? raw['features'] : null;
  if (features is! List) return const [];
  final places = <OfflinePlace>[];
  for (final value in features) {
    if (value is! Map) continue;
    final props = (value['properties'] as Map?) ?? const {};
    final context = (value['context'] as List?)?.whereType<Map>() ?? const [];
    final code =
        ((props['country_code'] as String?) ??
                context
                    .where((v) => '${v['id']}'.startsWith('country'))
                    .map(
                      (v) =>
                          (v['country_code'] as String?) ??
                          (v['short_code'] as String?) ??
                          '',
                    )
                    .firstOrNull ??
                '')
            .toUpperCase();
    if (!countryNames.containsKey(code) ||
        (country != null && code != country)) {
      continue;
    }
    final xy = value['center'];
    if (xy is! List || xy.length < 2) continue;
    final point = LatLng((xy[1] as num).toDouble(), (xy[0] as num).toDouble());
    if (!_inSea(point)) continue;
    final name = (value['text'] as String?)?.trim() ?? '';
    if (name.isEmpty) continue;
    final types = (value['place_type'] as List?)?.cast<Object?>() ?? const [];
    final type = types.isEmpty ? '' : '${types.first}';
    // "Bago Gallera, 8000 Davao City, Philippines" → "Davao City, Philippines"
    final parts = ('${value['place_name'] ?? ''}')
        .split(',')
        .map((s) => s.trim().replaceFirst(RegExp(r'^\d{3,}\s*'), ''))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isNotEmpty && parts.first == name) parts.removeAt(0);
    places.add(
      OfflinePlace(
        id: 'maptiler:${value['id']}',
        name: name,
        point: point,
        country: code,
        kind: switch (type) {
          'country' => 'PCLI',
          'region' || 'subregion' => 'ADM1',
          'county' => 'ADM2',
          'municipality' ||
          'municipal_district' ||
          'locality' ||
          'place' ||
          'neighbourhood' => 'PPL',
          'poi' => 'POI',
          'address' || 'road' || 'street' => 'ROAD',
          'major_landform' || 'landform' => 'LAND',
          _ => 'GEOCODE',
        },
        detail: parts.isEmpty ? null : parts.join(', '),
      ),
    );
  }
  return places;
}

/// Photon's answer as places. Strong on local spots: barangay halls,
/// schools, resorts, falls.
List<OfflinePlace> parsePhoton(String body, {String? country}) {
  final Object? raw;
  try {
    raw = jsonDecode(body);
  } on FormatException {
    return const [];
  }
  final features = raw is Map ? raw['features'] : null;
  if (features is! List) return const [];
  final places = <OfflinePlace>[];
  for (final f in features) {
    if (f is! Map) continue;
    final p = f['properties'];
    final xy = (f['geometry'] as Map?)?['coordinates'];
    if (p is! Map || xy is! List || xy.length < 2) continue;
    final code = (p['countrycode'] as String?)?.toUpperCase() ?? '';
    if (!countryNames.containsKey(code) ||
        (country != null && code != country)) {
      continue;
    }
    final point = LatLng((xy[1] as num).toDouble(), (xy[0] as num).toDouble());
    if (!_inSea(point)) continue;
    String? s(String key) {
      final v = (p[key] as String?)?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final name = s('name');
    if (name == null) continue;
    final where = <String>[];
    for (final part in [
      s('city') ?? s('town') ?? s('district') ?? s('county'),
      s('state'),
      countryNames[code],
    ]) {
      if (part != null && part != name && !where.contains(part)) {
        where.add(part);
      }
    }
    final key = s('osm_key') ?? '';
    final value = s('osm_value') ?? '';
    places.add(
      OfflinePlace(
        id: 'photon:${p['osm_type']}${p['osm_id']}',
        name: name,
        point: point,
        country: code,
        kind: switch (key) {
          'place' when value == 'island' || value == 'islet' => 'ISL',
          'place' when value == 'state' || value == 'province' => 'ADM1',
          'place' => 'PPL',
          'boundary' => 'ADM2',
          'natural' when value == 'beach' => 'BCH',
          'natural' when value == 'peak' || value == 'volcano' => 'PK',
          'natural' when value == 'water' => 'LK',
          'natural' => 'LAND',
          'waterway' when value == 'waterfall' => 'WTRF',
          'waterway' => 'STM',
          'tourism' when value == 'museum' => 'MUS',
          'aeroway' when value == 'aerodrome' => 'AIRP',
          'railway' when value == 'station' => 'RSTN',
          'leisure' when value == 'park' || value == 'nature_reserve' => 'PRK',
          'highway' => 'ROAD',
          _ => 'POI',
        },
        detail: where.isEmpty ? null : where.join(', '),
      ),
    );
  }
  return places;
}

/// Online and offline places, ranked together and without repeats.
///
/// How well the name matches comes first: the exact name; then names that
/// start with what was typed as whole words ("Coron Island" for "coron"),
/// then as part of a word ("Corona"); then other names it goes by; then
/// names containing every word typed; then anything else a service
/// suggested. Streets drop one step unless a street was asked for. Within
/// each step, nearer to [near] (where you're looking) and bigger places
/// come first.
List<OfflinePlace> rankPlaces(
  String text,
  List<OfflinePlace> places, {
  LatLng? near,
  int limit = 20,
}) {
  final query = normalizePlaceName(text);
  final words = query.split(' ').where((w) => w.isNotEmpty).toList();
  final wantsStreet = words.any(
    (w) => const {
      'street',
      'st',
      'road',
      'rd',
      'avenue',
      'ave',
      'highway',
    }.contains(w),
  );
  const distance = Distance();

  double score(OfflinePlace p) {
    final name = normalizePlaceName(p.name);
    final nameWords = name.split(' ');
    final aliases = p.aliases.map(normalizePlaceName);
    var tier = name == query
        ? 0
        : name.startsWith('$query ')
        ? 1
        : name.startsWith(query)
        ? 2
        : aliases.any((a) => a == query || a.startsWith(query))
        ? 3
        : words.every((w) => nameWords.any((n) => n.startsWith(w)))
        ? 4
        : 6; // a service's guess that doesn't match: always last
    if (p.category == 'Street' && !wantsStreet && tier < 6) tier += 1;
    var bonus = 0.0;
    if (near != null) {
      final km = distance.as(LengthUnit.Kilometer, near, p.point);
      bonus += 30 * math.exp(-km / 250); // up to 30, fading over ~500 km
    }
    if (p.population > 0) {
      bonus += math.min(10, math.log(p.population + 1) / math.ln10 * 1.6);
    }
    bonus += switch (p.category) {
      'Street' => wantsStreet ? 10 : -10,
      'Settlement' || 'Region' || 'Province' || 'Island' => 8,
      'Place' || 'Landmark' => 4,
      _ => 6,
    };
    return (8 - tier) * 100 + bonus;
  }

  final scored =
      <(double, int, OfflinePlace)>[
        for (var i = 0; i < places.length; i++)
          (score(places[i]), i, places[i]),
      ]..sort((a, b) {
        final by = b.$1.compareTo(a.$1);
        return by != 0 ? by : a.$2.compareTo(b.$2);
      });

  final result = <OfflinePlace>[];
  for (final (_, _, p) in scored) {
    final same = result.indexWhere(
      (q) =>
          q.id == p.id ||
          (q.country == p.country &&
              normalizePlaceName(q.name) == normalizePlaceName(p.name) &&
              distance(q.point, p.point) < _repeatMetres(q, p)),
    );
    if (same >= 0) {
      // The same place twice: keep the better-ranked one, with the more
      // specific location line of the two.
      final kept = result[same];
      int parts(String? d) => d == null ? 0 : d.split(',').length;
      if (parts(p.detail) > parts(kept.detail)) {
        result[same] = OfflinePlace(
          id: kept.id,
          name: kept.name,
          point: kept.point,
          country: kept.country,
          kind: kept.kind,
          population: kept.population,
          aliases: kept.aliases,
          detail: p.detail,
        );
      }
      continue;
    }
    result.add(p);
    if (result.length == limit) break;
  }
  return result;
}

/// How close two same-named results must be to be one place: wide for
/// islands, regions and nature, which the services centre differently;
/// tight for buildings and spots.
double _repeatMetres(OfflinePlace a, OfflinePlace b) {
  const wide = {
    'Island',
    'Region',
    'Province',
    'Nature',
    'Water',
    'Mountain',
    'Park',
  };
  if (wide.contains(a.category) || wide.contains(b.category)) return 20000;
  if (a.category == 'Settlement' || b.category == 'Settlement') return 3000;
  return 1000;
}
