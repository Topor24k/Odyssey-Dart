import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../config/map_config.dart';
import '../models/offline_place.dart';
import 'search_normalization.dart';

class HybridGeocoder {
  HybridGeocoder({http.Client? client}) : _providedClient = client;
  final http.Client? _providedClient;
  http.Client? _openedClient;
  http.Client get client => _openedClient ??= _providedClient ?? http.Client();
  Future<List<OfflinePlace>> search(
    String text,
    List<OfflinePlace> local, {
    String? country,
    String? category,
  }) async {
    final remote = <OfflinePlace>[];
    if (MapConfig.networkEnabled && MapConfig.maptilerKey.isNotEmpty) {
      try {
        final uri =
            Uri.parse(
              '${MapConfig.maptilerBase}/geocoding/${Uri.encodeComponent(text)}.json',
            ).replace(
              queryParameters: {
                'key': MapConfig.maptilerKey,
                'country':
                    country?.toLowerCase() ??
                    MapConfig.seaCountries
                        .map((s) => s.toLowerCase())
                        .join(','),
                'limit': '10',
                'bbox': '92,-11,141,29',
              },
            );
        final response = await client
            .get(uri)
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final raw = jsonDecode(response.body) as Map<String, Object?>;
          for (final value in raw['features'] as List<Object?>) {
            final r = value as Map<String, Object?>;
            final props = r['properties'] as Map<String, Object?>? ?? {};
            final context = (r['context'] as List<Object?>? ?? [])
                .cast<Map<String, Object?>>();
            final c =
                (props['country_code'] as String? ??
                        context
                            .where(
                              (v) => (v['id'] as String? ?? '').startsWith(
                                'country',
                              ),
                            )
                            .map(
                              (v) =>
                                  v['country_code'] as String? ??
                                  v['short_code'] as String? ??
                                  '',
                            )
                            .firstOrNull ??
                        '')
                    .toUpperCase();
            if (!countryNames.containsKey(c) ||
                (country != null && c != country)) {
              continue;
            }
            final xy = r['center'] as List<Object?>;
            final p = LatLng(
              (xy[1] as num).toDouble(),
              (xy[0] as num).toDouble(),
            );
            if (p.latitude < -11 ||
                p.latitude > 29 ||
                p.longitude < 92 ||
                p.longitude > 141) {
              continue;
            }
            final place = OfflinePlace(
              id: 'maptiler:${r['id']}',
              name: r['text'] as String? ?? r['place_name'] as String,
              point: p,
              country: c,
              kind:
                  (r['place_type'] as List<Object?>? ?? []).contains(
                    'municipality',
                  )
                  ? 'PPL'
                  : 'GEOCODE',
            );
            if (category == null || place.category == category) {
              remote.add(place);
            }
          }
        }
      } on Object {
        /* Local search remains available on timeout/key failure. */
      }
    }
    return mergePlaces(remote, local);
  }

  void close() => _openedClient?.close();
}

List<OfflinePlace> mergePlaces(
  List<OfflinePlace> online,
  List<OfflinePlace> offline,
) {
  final result = <OfflinePlace>[];
  for (final p in [...online, ...offline]) {
    if (result.any(
      (q) =>
          q.id == p.id ||
          (q.country == p.country &&
              normalizePlaceName(q.name) == normalizePlaceName(p.name) &&
              const Distance()(q.point, p.point) < 1000),
    )) {
      continue;
    }
    result.add(p);
    if (result.length == 20) break;
  }
  return result;
}
