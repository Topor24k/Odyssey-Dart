import 'dart:convert';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:odyssey_map/odyssey_map.dart';

class TinyAssets extends CachingAssetBundle {
  final reads = <String>[];
  bool failIndex = false;
  @override
  Future<ByteData> load(String key) async {
    reads.add(key);
    if (key.startsWith('packages/')) throw FlutterError('Standalone fixture');
    final name = key.split('/').last;
    final Object value = switch (name) {
      'manifest.json' => {
        'maxZoom': 11,
        'placeCount': 1,
        'dataBytes': 1024,
        'created': 'fixture',
        'chunks': ['tiles_000.bin'],
        'searchShards': {'ma': 'search_ma.json'},
        'countries': {for (final code in countryNames.keys) code: 1},
      },
      'tile_index.json' =>
        failIndex ? throw StateError('Corrupt fixture') : <String, Object?>{},
      'search_ma.json' => [
        [
          '1',
          'Manila',
          14.5995,
          120.9842,
          'PH',
          'PPLC',
          1000000,
          ['Manila'],
        ],
      ],
      _ => throw FlutterError('Unexpected fixture asset: $name'),
    };
    return ByteData.sublistView(
      Uint8List.fromList(utf8.encode(jsonEncode(value))),
    );
  }
}

class MemoryPins implements PinRepository {
  List<MapPin> pins = [];
  bool failWrite = false;
  @override
  Future<List<MapPin>> load() async => [...pins];
  @override
  Future<void> save(List<MapPin> next) async {
    if (failWrite) throw StateError('Device storage full');
    pins = [...next];
  }
}
