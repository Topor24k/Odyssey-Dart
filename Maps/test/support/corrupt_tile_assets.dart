import 'dart:convert';
import 'package:flutter/services.dart';

/// Keeps the real metadata but substitutes a damaged compressed tile.
class CorruptTileAssets extends CachingAssetBundle {
  CorruptTileAssets(this.source, {this.gzip = true});
  final AssetBundle source;
  final bool gzip;
  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('tile_index.json')) {
      return ByteData.sublistView(
        Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              '9/428/235': [0, 0, 4],
            }),
          ),
        ),
      );
    }
    if (key.endsWith('tiles_000.bin')) {
      return ByteData.sublistView(
        Uint8List.fromList(gzip ? [0x1f, 0x8b, 0x08, 0] : [0x0f, 0, 0, 0]),
      );
    }
    return source.load(key);
  }
}
