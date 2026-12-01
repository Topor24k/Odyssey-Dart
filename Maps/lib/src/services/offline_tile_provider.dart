import 'dart:async';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'offline_assets.dart';

/// All bytes come from bundled assets. Only requested chunks enter memory.
class OfflineTileProvider extends vt.VectorTileProvider with ChangeNotifier {
  OfflineTileProvider._(this.assets, this._index);
  final OfflineAssets assets;
  final Map<String, List<int>> _index;
  final _cache = <int, Uint8List>{};
  final _pending = <int, Future<Uint8List>>{};
  bool _disposed = false;
  bool _suspended = false;
  bool _scheduled = false;
  int _loads = 0;
  String? error;

  static Future<OfflineTileProvider> open(OfflineAssets assets) async {
    final raw = await assets.json('tile_index.json') as Map<String, Object?>;
    final index = raw.map(
      (key, value) => MapEntry(
        key,
        (value as List<Object?>).map((n) => (n as num).toInt()).toList(),
      ),
    );
    return OfflineTileProvider._(assets, index);
  }

  bool get loading => _loads > 0;
  int get cachedChunkCount => _cache.length;
  @override
  void onDecodeError() {
    if (_disposed || _suspended) return;
    error = 'A local map tile could not be decoded.';
    _changed();
  }

  @override
  int get minimumZoom => 0;
  @override
  int get maximumZoom => assets.manifest.maxZoom;
  @override
  bool get cacheBytesToDisk => false;
  @override
  String get cacheKey => 'odyssey-local-${assets.manifest.version}';

  @override
  Future<vt.TileResponse> load(
    vt.TileKey tile, {
    vt.CancellationToken? cancellation,
  }) async {
    if (_disposed || _suspended || cancellation?.isCancelled == true) {
      return const vt.TileResponseCancelled();
    }
    final entry = _index['${tile.z}/${tile.x}/${tile.y}'];
    if (entry == null) return const vt.TileResponseNotFound();
    _loads++;
    _changed();
    try {
      final chunk = await _chunk(entry[0]);
      if (_disposed || _suspended || cancellation?.isCancelled == true) {
        return const vt.TileResponseCancelled();
      }
      if (entry[1] < 0 || entry[2] < 0 || entry[1] + entry[2] > chunk.length) {
        throw const FormatException('Invalid tile offset');
      }
      var bytes = Uint8List.fromList(
        Uint8List.sublistView(chunk, entry[1], entry[1] + entry[2]),
      );
      // The web renderer receives plain MVT; native workers inflate off-thread.
      // A .bin asset's embedded gzip streams have no HTTP Content-Encoding.
      if (kIsWeb && bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
        bytes = const GZipDecoder().decodeBytes(
          bytes,
          verify: true,
          throwOnError: true,
          maxOutputSize: 32 * 1024 * 1024,
        );
      }
      return vt.TileResponseData(bytes);
    } on Object catch (failure) {
      if (!_disposed) {
        error = 'A local map tile could not be read or decompressed.';
      }
      return vt.TileResponseError(failure);
    } finally {
      _loads--;
      _changed();
    }
  }

  Future<Uint8List> _chunk(int id) {
    final cached = _cache.remove(id);
    if (cached != null) {
      _cache[id] = cached;
      return Future.value(cached);
    }
    return _pending.putIfAbsent(id, () async {
      try {
        final data = await assets.bundle.load(
          '${assets.prefix}${assets.manifest.chunks[id]}',
        );
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        if (!_disposed && !_suspended) {
          _cache[id] = bytes;
          while (_cache.length > 8) {
            _cache.remove(_cache.keys.first);
          }
        }
        return bytes;
      } finally {
        _pending.remove(id);
      }
    });
  }

  void releaseChunks() {
    _suspended = true;
    _cache.clear();
  }

  void resume() {
    _suspended = false;
  }

  void _changed() {
    if (_disposed || _scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _cache.clear();
    super.dispose();
  }
}
