import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../config/map_config.dart';
import '../services/offline_tile_provider.dart';
import 'editorial_map_theme.dart';
import 'offline_tile_layer.dart';

class HybridBasemap extends StatefulWidget {
  const HybridBasemap({
    super.key,
    required this.source,
    this.controls = true,
    this.controlsBottom = 130,
    this.satellite,
  });
  final OfflineTileProvider source;
  final bool controls;
  final double controlsBottom;
  final bool? satellite;

  /// Whether the map on screen is the offline Protomaps pack (rather than
  /// MapTiler's online map), so credits can name the right source.
  static final showingOffline = ValueNotifier<bool>(false);

  @override
  State<HybridBasemap> createState() => _HybridBasemapState();
}

class _HybridBasemapState extends State<HybridBasemap> {
  bool _failed = false, _localSatellite = false;
  bool get _satellite => widget.satellite ?? _localSatellite;
  bool get _offline =>
      !MapConfig.networkEnabled || MapConfig.maptilerKey.isEmpty || _failed;
  @override
  void didUpdateWidget(covariant HybridBasemap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.satellite != widget.satellite) _failed = false;
  }
  void _fail() {
    if (_failed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_failed) setState(() => _failed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final offline = _offline;
    if (HybridBasemap.showingOffline.value != offline) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => HybridBasemap.showingOffline.value = offline,
      );
    }

    return Stack(
      children: [
        if (_offline)
          OfflineTileLayer(source: widget.source)
        else
          TileLayer(
            key: ValueKey((_satellite, dark)),
            urlTemplate: MapConfig.tiles(_satellite, dark: dark),
            userAgentPackageName: 'odyssey_map',
            maxNativeZoom: _satellite ? 20 : 19,
            tileBuilder: _satellite
                ? null
                : EditorialMapTheme.tileBuilder(dark: dark),
            errorTileCallback: (_, _, _) => _fail(),
          ),
        if (widget.controls)
          Positioned(
            right: 16,
            bottom: widget.controlsBottom,
            child: Material(
              color: cs.surface.withValues(alpha: 0.94),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_offline)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          'Local map fallback',
                          style: TextStyle(fontSize: 11, color: cs.onSurface),
                        ),
                      ),
                    if (_failed)
                      TextButton(
                        onPressed: () => setState(() => _failed = false),
                        child: const Text('Retry online map'),
                      ),
                    Wrap(
                      spacing: 4,
                      children: [
                        ChoiceChip(
                          label: const Text('Default'),
                          selected: !_satellite,
                          selectedColor: cs.primary,
                          labelStyle: TextStyle(
                            color: !_satellite ? cs.onPrimary : cs.onSurface,
                            fontWeight: !_satellite
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                          side: BorderSide(
                            color: !_satellite ? cs.primary : cs.outlineVariant,
                          ),
                          shape: const StadiumBorder(),
                          onSelected: (_) => setState(() {
                            _localSatellite = false;
                            _failed = false;
                          }),
                        ),
                        ChoiceChip(
                          label: const Text('Satellite'),
                          selected: _satellite,
                          selectedColor: cs.primary,
                          labelStyle: TextStyle(
                            color: _satellite ? cs.onPrimary : cs.onSurface,
                            fontWeight: _satellite
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                          side: BorderSide(
                            color: _satellite ? cs.primary : cs.outlineVariant,
                          ),
                          shape: const StadiumBorder(),
                          onSelected: (_) => setState(() {
                            _localSatellite = true;
                            _failed = false;
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
