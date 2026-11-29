import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/map_config.dart';
import '../theme/odyssey_theme.dart';

/// Southeast Asia — Myanmar to Papua, Timor to Batanes. Every map stays
/// inside it and only its tiles are ever requested.
final seaRegion = LatLngBounds(
  const LatLng(-11.5, 92.0),
  const LatLng(28.6, 141.1),
);

/// Keeps a map's centre inside Southeast Asia, so it can't be panned away.
/// Every map using it must also start inside: give it [insideSea] as its
/// initial centre.
final seaConstraint = CameraConstraint.containCenter(bounds: seaRegion);

/// [point], or the nearest spot to it inside Southeast Asia.
LatLng insideSea(LatLng point) => LatLng(
  point.latitude.clamp(seaRegion.south, seaRegion.north),
  point.longitude.clamp(seaRegion.west, seaRegion.east),
);

/// The Philippines, where new pins start.
const philippinesCenter = LatLng(12.3, 122.4);

/// Map or satellite: one choice for every map in the app, remembered on
/// this phone.
abstract final class MapLook {
  static const _key = 'map.satellite';

  static final satellite = ValueNotifier<bool>(false);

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

/// Quiet, already-styled map tiles from MapTiler (a light style by day, a
/// dark one by night) so lime pins stand out — or satellite photos, when
/// [MapLook.satellite] is on. They need no colour filter, which keeps
/// panning and zooming smooth; sharp tiles load on high-density screens.
/// The key lives in lib/data/map_config.dart.
class PosterTiles extends StatelessWidget {
  const PosterTiles({super.key});

  @override
  Widget build(BuildContext context) {
    if (!MapConfig.hasKey) return const _MapUnavailable();
    return ValueListenableBuilder(
      valueListenable: MapLook.satellite,
      builder: (context, satellite, _) => Stack(
        fit: StackFit.expand,
        children: [
          // Fills the edges past Southeast Asia, where no tiles load.
          ColoredBox(color: satellite ? _satelliteSea : mapWater),
          TileLayer(
            // A fresh layer per look, so old tiles never linger.
            key: ValueKey(satellite),
            urlTemplate: MapConfig.tileUrl(
              dark: AppColors.isDark,
              satellite: satellite,
            ),
            retinaMode: RetinaMode.isHighDensity(context),
            userAgentPackageName: 'com.kayeen.odyssey',
            maxNativeZoom: 20,
            // Only Southeast Asia's tiles: nothing outside it is ever fetched.
            tileBounds: seaRegion,
            // Maps can be built while hidden in a tab; faded-in tiles that
            // load then never finish fading, so show them as they arrive.
            tileDisplay: const TileDisplay.instantaneous(),
          ),
        ],
      ),
    );
  }
}

/// The deep blue of open sea in the satellite photos.
const _satelliteSea = Color(0xFF0A1621);

/// Shown in place of the map when the app was built without a map key.
class _MapUnavailable extends StatelessWidget {
  const _MapUnavailable();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          'The map isn\'t available in this version yet. Your pins are '
          'still saved.',
          textAlign: TextAlign.center,
          style: OdysseyType.sans(13, color: AppColors.body),
        ),
      ),
    );
  }
}

/// The sea colour of the map tiles: the background before they load, and
/// past the edges of Southeast Asia, so the region blends into open sea.
Color get mapWater =>
    AppColors.isDark ? const Color(0xFF141414) : const Color(0xFFD1E6E9);

/// The attribution MapTiler and OpenStreetMap ask for.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.card.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        MapConfig.attribution,
        style: OdysseyType.sans(11, color: AppColors.body),
      ),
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
          map.move(c.center, (c.zoom + 1).clamp(3, 17));
        }),
        button(Icons.remove, 'Zoom out', () {
          final c = map.camera;
          map.move(c.center, (c.zoom - 1).clamp(3, 17));
        }),
        button(Icons.center_focus_strong_outlined, 'Show everything', onFit),
      ],
    );
  }
}
