import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import '../models/travel_place.dart';
import 'offline_assets.dart';

/// Loaded on request, then queried by geographic cells rather than name shards.
class TravelAtlas extends ChangeNotifier {
  TravelAtlas(this.assets);
  final OfflineAssets assets;
  final _cells = <String, List<TravelPlace>>{};
  bool enabled = false, loading = false, _ready = false, _disposed = false;
  String category = 'All';
  String? error;

  Future<void> toggle() async {
    enabled = !enabled;
    notifyListeners();
    if (enabled) await load();
  }

  Future<void> load() async {
    if (_ready || loading || _disposed) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final path = assets.prefix.replaceFirst(
        'assets/offline/',
        'assets/atlas/',
      );
      final raw =
          jsonDecode(
                await assets.bundle.loadString(
                  '${path}tourist_spots.json',
                  cache: false,
                ),
              )
              as List<Object?>;
      final next = <String, List<TravelPlace>>{};
      for (final row in raw) {
        final item = TravelPlace.fromJson(row as Map<String, Object?>);
        final point = item.place.point;
        final key = '${point.latitude.floor()}/${point.longitude.floor()}';
        (next[key] ??= []).add(item);
      }
      if (_disposed) return;
      _cells.addAll(next);
      _ready = true;
    } on Object {
      if (!_disposed) error = 'Places could not be opened.';
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void filter(String value) {
    category = value;
    notifyListeners();
  }

  Iterable<TravelPlace> visible(LatLngBounds bounds) sync* {
    if (!enabled) return;
    for (
      var lat = bounds.south.floor().clamp(-11, 29);
      lat <= bounds.north.ceil().clamp(-11, 29);
      lat++
    ) {
      for (
        var lng = bounds.west.floor().clamp(92, 141);
        lng <= bounds.east.ceil().clamp(92, 141);
        lng++
      ) {
        for (final item in _cells['$lat/$lng'] ?? <TravelPlace>[]) {
          if ((category == 'All' || category == item.category) &&
              bounds.contains(item.place.point)) {
            yield item;
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cells.clear();
    super.dispose();
  }
}
