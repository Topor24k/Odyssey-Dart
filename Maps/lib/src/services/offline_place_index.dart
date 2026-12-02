import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../models/offline_place.dart';
import 'offline_assets.dart';
import 'search_normalization.dart';
import 'travel_search.dart';
import 'hybrid_geocoder.dart';

class OfflinePlaceIndex {
  OfflinePlaceIndex(this.assets);
  final OfflineAssets assets;
  late final _travel = TravelSearch(assets);
  final _geocoder = HybridGeocoder();
  final _shards = <String, List<List<Object?>>>{};
  final _pending = <String, Future<List<List<Object?>>>>{};
  Future<void> _queue = Future.value();
  int _ticket = 0;
  int _cacheEpoch = 0;

  /// Places matching [text], best first; [near] (where the map is looking)
  /// breaks ties toward closer places.
  Future<List<OfflinePlace>> search(
    String text, {
    String? country,
    String? category,
    LatLng? near,
  }) {
    final ticket = ++_ticket;
    final query = normalizePlaceName(text);
    if (query.runes.length < 2 || query.isEmpty) return Future.value([]);
    final name = assets.manifest.searchShards[searchPrefix(query)];
    final operation = _queue.then<List<OfflinePlace>>((_) async {
      if (ticket != _ticket) return [];
      final rows = name == null ? <List<Object?>>[] : await _read(name);
      if (ticket != _ticket) return [];
      final extra = await _travel.rows();
      final ids = rows.map((r) => r[0]).toSet();
      if (ticket != _ticket) return [];
      return compute(_findPlaces, (
        query,
        [...rows, ...extra.where((r) => !ids.contains(r[0]))],
        assets.manifest.searchFormat >= 2,
        country,
        category,
      ));
    });
    _queue = operation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return operation.then((local) async {
      if (ticket != _ticket) return <OfflinePlace>[];
      final merged = await _geocoder.search(
        text,
        local,
        country: country,
        category: category,
        near: near,
      );
      return ticket == _ticket ? merged : <OfflinePlace>[];
    });
  }

  Future<List<List<Object?>>> _read(String name) {
    final cached = _shards.remove(name);
    if (cached != null) {
      _shards[name] = cached;
      return Future.value(cached);
    }
    return _pending.putIfAbsent(name, () async {
      final epoch = _cacheEpoch;
      try {
        final raw = await assets.json(name) as List<Object?>;
        final rows = raw.map((r) => (r as List<Object?>)).toList();
        if (epoch == _cacheEpoch) {
          _shards[name] = rows;
          while (_shards.length > 2) {
            _shards.remove(_shards.keys.first);
          }
        }
        return rows;
      } finally {
        _pending.remove(name);
      }
    });
  }

  void cancel() {
    _ticket++;
  }

  void dispose() {
    release();
    _geocoder.close();
  }

  void release() {
    cancel();
    _cacheEpoch++;
    _shards.clear();
    _travel.release();
  }
}

List<OfflinePlace> _findPlaces(
  (String, List<List<Object?>>, bool, String?, String?) input,
) {
  final (query, rows, normalized, country, category) = input;
  final terms = query.split(' ');
  final matches = <(int, List<Object?>)>[];
  int compare((int, List<Object?>) a, (int, List<Object?>) b) {
    final rank = a.$1.compareTo(b.$1);
    if (rank != 0) return rank;
    final population = (b.$2[6] as num).compareTo(a.$2[6] as num);
    return population != 0
        ? population
        : (a.$2[1] as String).compareTo(b.$2[1] as String);
  }

  for (final row in rows) {
    if (country != null && row[4] != country) continue;
    if (category != null && categoryForKind(row[5] as String) != category) {
      continue;
    }
    final values = (row[7] as List<Object?>).cast<String>();
    final aliases = normalized
        ? values
        : values.map(normalizePlaceName).toList();
    final words = aliases.expand((a) => a.split(' '));
    if (!terms.every((term) => words.any((word) => word.startsWith(term)))) {
      continue;
    }
    final name = normalized && aliases.isNotEmpty
        ? aliases.first
        : normalizePlaceName(row[1] as String);
    final rank = name == query
        ? 0
        : name.startsWith(query)
        ? 1
        : aliases.contains(query)
        ? 2
        : 3;
    final candidate = (rank, row);
    var position = matches.indexWhere((old) => compare(candidate, old) < 0);
    if (position == -1) position = matches.length;
    if (position < 20) {
      matches.insert(position, candidate);
      if (matches.length > 20) matches.removeLast();
    }
  }
  return matches.map((r) => OfflinePlace.fromRow(r.$2)).toList();
}
