import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../data/map_config.dart';
import '../theme/odyssey_theme.dart';

/// Southeast Asia — Myanmar to Papua, Timor to Batanes. Every map's centre
/// stays inside it.
final seaRegion = LatLngBounds(
  const LatLng(-11.5, 92.0),
  const LatLng(28.6, 141.1),
);

/// Keeps a map's centre inside Southeast Asia, so it can't be panned away.
/// The map itself carries on past the edges (no tiles are cut off), so
/// there's never a blank corner. Every map using it must also start
/// inside: give it [insideSea] as its initial centre.
final seaConstraint = CameraConstraint.containCenter(bounds: seaRegion);

/// How far out every map can zoom: about the width of Southeast Asia on a
/// phone, never the whole world.
const seaMinZoom = 3.5;

/// [point], or the nearest spot to it inside Southeast Asia.
LatLng insideSea(LatLng point) => LatLng(
  point.latitude.clamp(seaRegion.south, seaRegion.north),
  point.longitude.clamp(seaRegion.west, seaRegion.east),
);

/// The Philippines, where new pins start.
const philippinesCenter = LatLng(12.3, 122.4);

/// Groups [items] that would sit within [radius] pixels of each other at
/// [zoom], so a zoomed-out map shows one pin per area instead of a pile.
/// Heavier items (more reactions) are placed first, so each group leads
/// with its most popular item; the rest follow in their original order.
List<List<T>> clusterPins<T>(
  List<T> items, {
  required LatLng Function(T) point,
  required int Function(T) weight,
  required Crs crs,
  required double zoom,
  double radius = 56,
}) {
  final order = [for (var i = 0; i < items.length; i++) i]
    ..sort((a, b) {
      final w = weight(items[b]).compareTo(weight(items[a]));
      return w != 0 ? w : a.compareTo(b);
    });
  final heads = <(Offset, List<T>)>[];
  for (final i in order) {
    final at = crs.latLngToOffset(point(items[i]), zoom);
    final near = heads.where((h) => (h.$1 - at).distance < radius);
    if (near.isEmpty) {
      heads.add((at, [items[i]]));
    } else {
      near.first.$2.add(items[i]);
    }
  }
  return [for (final h in heads) h.$2];
}

/// Map or satellite: one choice for every map in the app, remembered on
/// this phone.
abstract final class MapLook {
  static const _key = 'map.satellite';

  static final satellite = ValueNotifier<bool>(false);

  /// True once OpenFreeMap couldn't be reached and the backup map is
  /// showing instead, so the credit names the right source.
  static final usingBackup = ValueNotifier<bool>(false);

  static Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      satellite.value = prefs.getBool(_key) ?? false;
    } on Exception catch (e) {
      debugPrint('Map preference unavailable: $e');
    }
  }

  static Future<void> toggle() async {
    satellite.value = !satellite.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, satellite.value);
    } on Exception catch (e) {
      debugPrint('Could not save map preference: $e');
    }
  }
}

/// OpenFreeMap's styles, each read once per run. A failed read is
/// forgotten, so the next map tries again.
abstract final class _Styles {
  static final _reads = <bool, Future<Style>>{};

  static Future<Style> of({required bool dark}) => _reads[dark] ??= _read(dark);

  static Future<Style> _read(bool dark) async {
    try {
      final style = await StyleReader(
        uri: MapConfig.styleUrl(dark: dark),
        httpHeaders: const {'User-Agent': 'Odyssey (com.kayeen.odyssey)'},
      ).read();
      MapLook.usingBackup.value = false;
      // Both styles arrive without a name, and the renderer files drawn
      // tiles by name: name them, so light and dark tiles never mix.
      return Style(
        theme: style.theme.copyWith(
          id: dark ? 'openfreemap-dark' : 'openfreemap-positron',
        ),
        providers: style.providers,
        sprites: style.sprites,
      );
    } on Object catch (e) {
      debugPrint('OpenFreeMap style unavailable: $e');
      _reads.remove(dark);
      MapLook.usingBackup.value = true;
      rethrow;
    }
  }
}

/// The map underneath every pin: OpenFreeMap's quiet style (light by day,
/// dark by night) so lime pins stand out, or satellite photos when
/// [MapLook.satellite] is on. The drawn map is turned into images as it
/// loads, so panning and zooming stay smooth.
class PosterTiles extends StatelessWidget {
  const PosterTiles({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: MapLook.satellite,
      builder: (context, satellite, _) => Stack(
        fit: StackFit.expand,
        children: [
          // Shows for the moment before the first tiles arrive.
          ColoredBox(color: satellite ? _satelliteSea : mapWater),
          if (satellite)
            _rasterLayer(context, MapConfig.satelliteUrl, 'satellite')
          else
            _StreetMap(dark: AppColors.isDark),
        ],
      ),
    );
  }
}

/// Big 512px tiles from MapTiler: a quarter of the requests of small ones.
Widget _rasterLayer(BuildContext context, String url, String name) => TileLayer(
  // A fresh layer per look, so old tiles never linger.
  key: ValueKey(name),
  urlTemplate: url,
  tileDimension: 512,
  zoomOffset: -1,
  retinaMode: RetinaMode.isHighDensity(context),
  userAgentPackageName: 'com.kayeen.odyssey',
  maxNativeZoom: 20,
  // Maps can be built while hidden in a tab; faded-in tiles that load
  // then never finish fading, so show them as they arrive.
  tileDisplay: const TileDisplay.instantaneous(),
);

class _StreetMap extends StatelessWidget {
  const _StreetMap({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Style>(
      future: _Styles.of(dark: dark),
      builder: (context, read) {
        if (read.hasError) {
          // OpenFreeMap is down or unreachable: keep the map working.
          return _rasterLayer(
            context,
            MapConfig.backupUrl(dark: dark),
            'backup-$dark',
          );
        }
        final style = read.data;
        if (style == null) return const SizedBox.shrink();
        return VectorTileLayer(
          key: ValueKey('street-$dark'),
          theme: style.theme,
          sprites: style.sprites,
          tileProviders: style.providers,
          layerMode: VectorTileLayerMode.raster,
        );
      },
    );
  }
}

/// The deep blue of open sea in the satellite photos.
const _satelliteSea = Color(0xFF0A1621);

/// The colour of the sea in the map's style: the background for the moment
/// before tiles load.
Color get mapWater =>
    AppColors.isDark ? const Color(0xFF1B1B1D) : const Color(0xFFC2C8CA);

/// The credit the map's sources ask for, folded into a small "i" button in
/// a corner so it never covers the map. Tap it to read the credit.
class MapCredit extends StatefulWidget {
  const MapCredit({super.key});

  @override
  State<MapCredit> createState() => _MapCreditState();
}

class _MapCreditState extends State<MapCredit> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([MapLook.satellite, MapLook.usingBackup]),
      builder: (context, _) {
        final text = MapLook.satellite.value || MapLook.usingBackup.value
            ? MapConfig.maptilerCredit
            : MapConfig.openFreeMapCredit;
        return Semantics(
          button: true,
          expanded: _open,
          label: _open ? 'Map credit: $text' : 'Map credit',
          excludeSemantics: true,
          child: Material(
            color: AppColors.card.withValues(alpha: 0.94),
            shape: StadiumBorder(side: BorderSide(color: AppColors.line)),
            elevation: 1,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => setState(() => _open = !_open),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(5, 5, _open ? 12 : 5, 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _open
                            ? Icons.close_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.ink,
                      ),
                      if (_open) ...[
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 230),
                          child: Text(
                            text,
                            style: OdysseyType.sans(11, color: AppColors.body),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A numbered pin for a stop on a plan's route.
class StopPin extends StatelessWidget {
  const StopPin({super.key, required this.number, this.highlight = false});

  final int number;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: highlight ? AppColors.accent : AppColors.inkCard,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '$number',
        style: OdysseyType.sans(
          12,
          color: highlight ? AppColors.onAccent : AppColors.onInkCard,
          weight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Satellite on/off, zoom in, zoom out and fit-all buttons for a map.
class MapZoomControls extends StatelessWidget {
  const MapZoomControls({super.key, required this.map, required this.onFit});

  final MapController map;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) {
    Widget button(
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool on = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tooltip(
        message: label,
        child: Semantics(
          button: true,
          toggled: on ? true : null,
          child: Material(
            color: on ? AppColors.accent : AppColors.card,
            shape: CircleBorder(
              side: BorderSide(color: on ? AppColors.accent : AppColors.line),
            ),
            elevation: 1,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  icon,
                  color: on ? AppColors.onAccent : AppColors.ink,
                  size: 22,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder(
          valueListenable: MapLook.satellite,
          builder: (context, satellite, _) => button(
            Icons.satellite_alt_rounded,
            satellite ? 'Satellite on, tap for the map' : 'Satellite view',
            MapLook.toggle,
            on: satellite,
          ),
        ),
        const SizedBox(height: 4),
        button(Icons.add, 'Zoom in', () {
          final c = map.camera;
          map.move(c.center, (c.zoom + 1).clamp(seaMinZoom, 17));
        }),
        button(Icons.remove, 'Zoom out', () {
          final c = map.camera;
          map.move(c.center, (c.zoom - 1).clamp(seaMinZoom, 17));
        }),
        button(Icons.center_focus_strong_outlined, 'Show everything', onFit),
      ],
    );
  }
}
