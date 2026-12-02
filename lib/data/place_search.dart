import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// What sort of place a search found, for its icon and how close to zoom.
enum PlaceKind {
  spot,
  street,
  neighbourhood,
  town,
  city,
  province,
  country,
  nature,
  water,
  stay,
  food,
  transport,
}

/// A place found by [PlaceSearch].
@immutable
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.detail,
    required this.point,
    required this.kind,
    this.country = '',
    this.extent,
  });

  final String name;

  /// The country's two-letter code, e.g. "PH".
  final String country;

  /// Where it is, e.g. "Coron, Palawan, Philippines".
  final String detail;
  final LatLng point;
  final PlaceKind kind;

  /// The area it covers, for cities, islands, lakes and the like.
  final LatLngBounds? extent;

  /// A wide area (a city, an island) that's best shown whole, rather than
  /// one spot to zoom in on.
  bool get isArea =>
      extent != null &&
      const {
        PlaceKind.neighbourhood,
        PlaceKind.town,
        PlaceKind.city,
        PlaceKind.province,
        PlaceKind.country,
        PlaceKind.nature,
        PlaceKind.water,
      }.contains(kind);

  /// How close to zoom in when the place is shown as a spot.
  double get zoom => switch (kind) {
    PlaceKind.spot ||
    PlaceKind.street ||
    PlaceKind.stay ||
    PlaceKind.food ||
    PlaceKind.transport => 16,
    PlaceKind.neighbourhood => 14,
    PlaceKind.nature || PlaceKind.water || PlaceKind.town => 13,
    PlaceKind.city => 12,
    PlaceKind.province => 8,
    PlaceKind.country => 5,
  };
}

class PlaceSearchException implements Exception {
  const PlaceSearchException(this.status);

  final int status;

  @override
  String toString() => 'Place search failed ($status)';
}

/// Finds places in Southeast Asia by name with Photon
/// (https://photon.komoot.io): free, no key, built on OpenStreetMap, and
/// quick enough to search as you type. Only places in Southeast Asian
/// countries are kept, and results nearer the map's centre are preferred.
///
/// Odyssey is made for travellers in the Philippines, and many Philippine
/// names are shared by villages across Indonesia and Malaysia. So the
/// Philippines is searched on its own too, and notable Philippine places
/// whose names contain every word typed (towns, islands, lakes, beaches,
/// parks, sights) come first: "Kayangan" finds Kayangan Lake in Coron
/// before the Indonesian villages called Kayangan. Hamlets, streets and
/// restaurants never jump the queue, so "Bali" still means Bali.
abstract final class PlaceSearch {
  /// Replaceable in tests.
  static http.Client client = http.Client();

  /// Southeast Asia's countries.
  static const _countries = {
    'PH', 'ID', 'MY', 'SG', 'TH', 'VN', 'LA', 'KH', 'MM', 'BN', 'TL', //
  };

  static const _seaBox = '92,-11.5,141.1,28.6';
  static const _philippinesBox = '116.9,4.5,126.7,21.2';

  static Future<List<PlaceResult>> find(
    String query, {
    LatLng? near,
    int limit = 8,
  }) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    Object? failure;
    Future<List<PlaceResult>?> ask(String box, int count) async {
      try {
        return await _ask(q, box: box, near: near, count: count);
      } on Object catch (e) {
        failure ??= e;
        return null;
      }
    }

    // Ask for extra: some fall outside Southeast Asia or repeat.
    final answers = await Future.wait([
      ask(_seaBox, limit + 7),
      ask(_philippinesBox, 10),
    ]);
    final sea = answers[0];
    final home = answers[1];
    if (sea == null && home == null) throw failure!;
    return rank(q, sea ?? const [], home ?? const []).take(limit).toList();
  }

  static Future<List<PlaceResult>> _ask(
    String q, {
    required String box,
    required LatLng? near,
    required int count,
  }) async {
    final uri = Uri.https('photon.komoot.io', '/api/', {
      'q': q,
      'limit': '$count',
      'lang': 'en',
      'bbox': box,
      if (near != null) ...{
        'lat': near.latitude.toStringAsFixed(4),
        'lon': near.longitude.toStringAsFixed(4),
      },
    });
    final response = await client
        .get(uri, headers: const {'User-Agent': 'Odyssey (com.kayeen.odyssey)'})
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw PlaceSearchException(response.statusCode);
    }
    return parse(utf8.decode(response.bodyBytes));
  }

  /// A name for a pin dropped at [point], like "Cadiz, Negros Occidental".
  /// `null` when there's no connection or nothing to name there; the person
  /// then types one.
  static Future<String?> nameAt(LatLng point) async {
    final uri = Uri.https('photon.komoot.io', '/reverse', {
      'lat': point.latitude.toStringAsFixed(5),
      'lon': point.longitude.toStringAsFixed(5),
      'lang': 'en',
      'limit': '1',
    });
    try {
      final response = await client
          .get(
            uri,
            headers: const {'User-Agent': 'Odyssey (com.kayeen.odyssey)'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      return pinName(utf8.decode(response.bodyBytes));
    } on Object {
      return null;
    }
  }

  /// A short pin name from Photon's reverse answer. Roads and houses are
  /// named by their town instead, since a story happens in a place.
  @visibleForTesting
  static String? pinName(String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return null;
    }
    final features = json is Map ? json['features'] : null;
    if (features is! List || features.isEmpty) return null;
    final f = features.first;
    final p = f is Map ? f['properties'] : null;
    if (p is! Map) return null;
    final country = (p['countrycode'] as String?)?.toUpperCase();
    if (country != null && !_countries.contains(country)) return null;
    String? s(String key) {
      final v = (p[key] as String?)?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final town = s('city') ?? s('town') ?? s('district') ?? s('locality');
    final region = s('state') ?? s('county');
    final name = s('name');
    final type = s('type');
    final small = type == null || const {'house', 'street'}.contains(type);
    final first = (!small ? name : null) ?? town ?? name ?? region;
    if (first == null) return null;
    String? second;
    for (final part in [town, region]) {
      if (part != null && part != first) {
        second = part;
        break;
      }
    }
    return second == null ? first : '$first, $second';
  }

  /// Kinds of place that are worth seeing first when they're in the
  /// Philippines.
  static const _notable = {
    PlaceKind.city,
    PlaceKind.town,
    PlaceKind.province,
    PlaceKind.nature,
    PlaceKind.water,
    PlaceKind.spot,
    PlaceKind.stay,
  };

  /// Southeast Asia's results in Photon's order — unless none of the top
  /// five is in the Philippines: then up to three notable Philippine places
  /// that contain every word of [query] go first. Other Philippine matches
  /// follow at the end, without repeats.
  @visibleForTesting
  static List<PlaceResult> rank(
    String query,
    List<PlaceResult> sea,
    List<PlaceResult> home,
  ) {
    final words = [
      for (final w in query.toLowerCase().split(RegExp(r'\s+')))
        if (w.isNotEmpty) w,
    ];
    bool matches(PlaceResult r) {
      final name = r.name.toLowerCase();
      return words.every(name.contains);
    }

    final philippine = [
      for (final r in home)
        if (r.country == 'PH' && matches(r)) r,
    ];
    final seaHasPhilippines = sea.take(5).any((r) => r.country == 'PH');
    final ranked = <PlaceResult>[
      if (!seaHasPhilippines)
        ...philippine.where((r) => _notable.contains(r.kind)).take(3),
    ];
    for (final r in [...sea, ...philippine]) {
      if (!ranked.any((o) => _repeats(o, r))) ranked.add(r);
    }
    return ranked;
  }

  /// The same name again within half a kilometre.
  static bool _repeats(PlaceResult a, PlaceResult b) =>
      a.name.toLowerCase() == b.name.toLowerCase() &&
      const Distance().as(LengthUnit.Meter, a.point, b.point) < 500;

  /// Photon's answer, as places: Southeast Asia only, without repeats
  /// (the same name again within half a kilometre, like a bus stop named
  /// after the mall beside it).
  @visibleForTesting
  static List<PlaceResult> parse(String body) {
    final json = jsonDecode(body);
    final features = json is Map ? json['features'] : null;
    if (features is! List) return const [];
    final found = <PlaceResult>[];
    for (final f in features) {
      if (f is! Map) continue;
      final p = f['properties'];
      final coordinates = (f['geometry'] as Map?)?['coordinates'];
      if (p is! Map || coordinates is! List || coordinates.length < 2) {
        continue;
      }
      final country = (p['countrycode'] as String?)?.toUpperCase();
      if (country != null && !_countries.contains(country)) continue;
      final name = (p['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final point = LatLng(
        (coordinates[1] as num).toDouble(),
        (coordinates[0] as num).toDouble(),
      );
      final place = PlaceResult(
        name: name,
        detail: _detail(p, name),
        point: point,
        kind: _kind(p),
        country: country ?? '',
        extent: _extent(p['extent']),
      );
      if (found.any((r) => _repeats(r, place))) continue;
      found.add(place);
    }
    return found;
  }

  /// Town, province, country — skipping any that repeat the name.
  static String _detail(Map p, String name) {
    String? s(String key) {
      final v = (p[key] as String?)?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final parts = <String>[];
    for (final part in [
      s('city') ?? s('district'),
      s('county') ?? s('state'),
      s('country'),
    ]) {
      if (part == null || part == name || parts.contains(part)) continue;
      parts.add(part);
    }
    return parts.join(', ');
  }

  static PlaceKind _kind(Map p) {
    final key = p['osm_key'] as String? ?? '';
    final value = p['osm_value'] as String? ?? '';
    final type = p['type'] as String? ?? '';
    switch (key) {
      case 'place':
        return switch (value) {
          'city' => PlaceKind.city,
          'town' || 'municipality' => PlaceKind.town,
          'island' || 'islet' || 'archipelago' => PlaceKind.nature,
          'state' || 'province' || 'region' => PlaceKind.province,
          'country' => PlaceKind.country,
          _ => PlaceKind.neighbourhood,
        };
      case 'boundary':
        return switch (type) {
          'city' => PlaceKind.city,
          'county' || 'state' => PlaceKind.province,
          'country' => PlaceKind.country,
          _ => PlaceKind.neighbourhood,
        };
      case 'natural':
        return const {'water', 'bay', 'strait', 'spring'}.contains(value)
            ? PlaceKind.water
            : PlaceKind.nature;
      case 'water' || 'waterway':
        return PlaceKind.water;
      case 'leisure':
        return const {'park', 'nature_reserve', 'garden'}.contains(value)
            ? PlaceKind.nature
            : PlaceKind.spot;
      case 'tourism':
        return const {
              'hotel',
              'hostel',
              'guest_house',
              'motel',
              'resort',
              'apartment',
              'camp_site',
            }.contains(value)
            ? PlaceKind.stay
            : PlaceKind.spot;
      case 'amenity':
        return const {
              'restaurant',
              'cafe',
              'fast_food',
              'bar',
              'pub',
              'food_court',
            }.contains(value)
            ? PlaceKind.food
            : value == 'bus_station' || value == 'ferry_terminal'
            ? PlaceKind.transport
            : PlaceKind.spot;
      case 'aeroway' || 'railway' || 'public_transport':
        return PlaceKind.transport;
      case 'highway':
        return value == 'bus_stop' ? PlaceKind.transport : PlaceKind.street;
      default:
        return PlaceKind.spot;
    }
  }

  /// Photon's extent is [west, north, east, south].
  static LatLngBounds? _extent(Object? e) {
    if (e is! List || e.length != 4) return null;
    final v = [for (final n in e) (n as num).toDouble()];
    if (v[0] == v[2] || v[1] == v[3]) return null;
    return LatLngBounds(LatLng(v[3], v[0]), LatLng(v[1], v[2]));
  }
}
