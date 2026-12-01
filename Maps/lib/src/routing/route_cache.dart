import 'dart:convert';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'routing_provider.dart';

String routeCacheKey(LatLng a, LatLng b, TravelMode mode) =>
    '${a.latitude.toStringAsFixed(4)},${a.longitude.toStringAsFixed(4)}:'
    '${b.latitude.toStringAsFixed(4)},${b.longitude.toStringAsFixed(4)}:${mode.name}';

class RouteCache {
  RouteCache({
    this.capacity = 64,
    DateTime Function()? clock,
    this.persist = true,
  }) : clock = clock ?? DateTime.now;
  static final shared = RouteCache();
  static const ttl = Duration(days: 7);
  final int capacity;
  final DateTime Function() clock;
  final bool persist;
  final _entries = <String, (DateTime, RouteResult)>{};
  Future<void>? _loaded;
  Future<void> _writes = Future.value();

  Future<void> _load() async {
    if (!persist) return;
    try {
      final text = (await SharedPreferences.getInstance()).getString(
        'odyssey.map.routes.v1',
      );
      if (text == null) return;
      for (final item in (jsonDecode(text) as List<Object?>).take(capacity)) {
        try {
          final r = item as Map<String, Object?>;
          final date = DateTime.parse(r['at'] as String);
          if (clock().difference(date) >= ttl || date.isAfter(clock())) {
            continue;
          }
          final points = (r['points'] as List<Object?>).map((v) {
            final p = v as List<Object?>;
            return LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble());
          }).toList();
          if (points.length < 2 ||
              points.any(
                (p) =>
                    !p.latitude.isFinite ||
                    !p.longitude.isFinite ||
                    p.latitude.abs() > 90 ||
                    p.longitude.abs() > 180,
              )) {
            continue;
          }
          final route = RouteResult(
            points,
            (r['metres'] as num).toDouble(),
            (r['seconds'] as num).toDouble(),
            const [],
            0,
            0,
            mode: TravelMode.values.byName(r['mode'] as String),
            source: r['source'] as String,
            notice: r['notice'] as String?,
          );
          if (!route.metres.isFinite ||
              route.metres < 0 ||
              !route.seconds.isFinite ||
              route.seconds < 0) {
            continue;
          }
          _entries[r['key'] as String] = (date, route);
        } on Object {
          /* Ignore an invalid cache row, never the route itself. */
        }
      }
    } on Object {
      /* Storage is optional. */
    }
  }

  Future<RouteResult?> get(String key) async {
    await (_loaded ??= _load());
    final entry = _entries.remove(key);
    if (entry == null ||
        clock().difference(entry.$1) >= ttl ||
        entry.$1.isAfter(clock())) {
      return null;
    }
    _entries[key] = entry;
    return entry.$2;
  }

  Future<void> put(String key, RouteResult result) async {
    if (result.isStraightLine) return;
    await (_loaded ??= _load());
    _entries.removeWhere((_, v) => clock().difference(v.$1) >= ttl);
    _entries.remove(key);
    _entries[key] = (clock(), result);
    while (_entries.length > capacity) {
      _entries.remove(_entries.keys.first);
    }
    if (!persist) return;
    final encoded = jsonEncode([
      for (final e in _entries.entries)
        {
          'key': e.key,
          'at': e.value.$1.toIso8601String(),
          'mode': e.value.$2.mode.name,
          'metres': e.value.$2.metres,
          'seconds': e.value.$2.seconds,
          'source': e.value.$2.source,
          'notice': e.value.$2.notice,
          'points': [
            for (final p in e.value.$2.points) [p.latitude, p.longitude],
          ],
        },
    ]);
    _writes = _writes.then((_) async {
      try {
        await (await SharedPreferences.getInstance()).setString(
          'odyssey.map.routes.v1',
          encoded,
        );
      } on Object {
        /* A quota/storage failure must not fail directions. */
      }
    });
    await _writes;
  }
}
