import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import '../services/offline_tile_provider.dart';
import '../services/render_budget.dart';
import 'offline_map_theme.dart';

class OfflineTileLayer extends StatefulWidget {
  const OfflineTileLayer({super.key, required this.source});
  final OfflineTileProvider source;

  @override
  State<OfflineTileLayer> createState() => _OfflineTileLayerState();
}

class _OfflineTileLayerState extends State<OfflineTileLayer> {
  late final _providers = vt.TileProviders({'local': widget.source});
  vt.Theme? _theme;
  bool? _dark;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_theme == null || dark != _dark) {
      _dark = dark;
      _theme = offlineVectorTheme(
        dark: dark,
        packaged: widget.source.assets.prefix.startsWith('packages/'),
      );
    }
    return vt.VectorTileLayer(
      theme: _theme!,
      tileProviders: _providers,
      tileOffset: vt.TileOffset.none,
      panBuffer: 0,
      diskCacheMaximumSizeInBytes: 0,
      memoryCacheMaxBytes: 32 * 1024 * 1024,
      rasterCacheMaxBytes: offlineRasterBudget(
        MapCamera.of(context).nonRotatedSize,
        MediaQuery.devicePixelRatioOf(context),
      ),
      concurrency: 2,
      labelMode: vt.LabelMode.tile,
      logger: const vt.Logger.console(),
      labelFadeDuration: Duration.zero,
      tileFadeDuration: Duration.zero,
    );
  }
}
