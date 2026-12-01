import 'package:flutter/material.dart';
import '../services/offline_assets.dart';
import '../services/offline_tile_provider.dart';
import 'hybrid_basemap.dart';

/// Basemap adapter for the host's existing route previews and place picker.
/// Must be used as a child of FlutterMap. No online fallback is provided.
Widget odysseyLocalTiles() => const _LocalMapTiles();

class _LocalMapTiles extends StatefulWidget {
  const _LocalMapTiles();
  @override
  State<_LocalMapTiles> createState() => _LocalMapTilesState();
}

class _LocalMapTilesState extends State<_LocalMapTiles> {
  OfflineTileProvider? _source;
  bool _disposed = false;
  late final _future = _open();

  Future<OfflineTileProvider> _open() async {
    final provider = await OfflineTileProvider.open(await OfflineAssets.open());
    if (_disposed) {
      provider.dispose();
    } else {
      _source = provider;
    }
    return provider;
  }

  @override
  void dispose() {
    _disposed = true;
    _source?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<OfflineTileProvider>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasData) return HybridBasemap(source: snapshot.data!,controls:false);
      if (snapshot.hasError) {
        return const Positioned.fill(
          child: Center(child: Text('Local map unavailable.')),
        );
      }
      return const SizedBox.shrink();
    },
  );
}
