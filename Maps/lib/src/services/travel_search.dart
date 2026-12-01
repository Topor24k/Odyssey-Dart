import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'offline_assets.dart';
import 'search_normalization.dart';

class TravelSearch {
  TravelSearch(this.assets);
  final OfflineAssets assets;
  Future<List<List<Object?>>>? _future;
  Future<List<List<Object?>>> rows() => _future ??= _load();
  Future<List<List<Object?>>> _load() async {
    try {
      final prefix = assets.prefix.replaceFirst(
        'assets/offline/',
        'assets/atlas/',
      );
      final raw =
          jsonDecode(
                await assets.bundle.loadString(
                  '${prefix}tourist_spots.json',
                  cache: false,
                ),
              )
              as List<Object?>;
      return [for (final item in raw) _row(item as Map<String, Object?>)];
    } on FlutterError {
      return [];
    }
  }

  List<Object?> _row(Map<String, Object?> item) => [
    item['id'],
    item['name'],
    item['lat'],
    item['lng'],
    item['country'],
    item['kind'],
    0,
    [normalizePlaceName(item['name'] as String)],
  ];
  void release() {
    _future = null;
  }
}
