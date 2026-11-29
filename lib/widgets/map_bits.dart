import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../theme/odyssey_theme.dart';

/// Southeast Asia, for fitting the whole region on screen.
final seaRegion = LatLngBounds(
  const LatLng(-10.5, 94.0),
  const LatLng(24.5, 125.0),
);

/// Quiet, already-styled map tiles (CARTO's Positron by day, Dark Matter
/// by night, both drawn from OpenStreetMap) so lime pins stand out. They
/// need no colour filter, which keeps panning and zooming smooth; sharp
/// tiles load on high-density screens. For heavy public use, CARTO asks
/// for an account.
class PosterTiles extends StatelessWidget {
  const PosterTiles({super.key});

  @override
  Widget build(BuildContext context) {
    return TileLayer(
      urlTemplate: AppColors.isDark
          ? 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
          : 'https://basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
      retinaMode: RetinaMode.isHighDensity(context),
      userAgentPackageName: 'com.odyssey.journal',
      maxNativeZoom: 19,
      // Maps can be built while hidden in a tab; faded-in tiles that load
      // then never finish fading, so show them as soon as they arrive.
      tileDisplay: const TileDisplay.instantaneous(),
    );
  }
}

/// The map's background before tiles load: close to the tiles' land.
Color get mapWater =>
    AppColors.isDark ? const Color(0xFF1B1C1A) : const Color(0xFFEDEFEA);

/// The attribution OpenStreetMap and CARTO ask for.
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
        '© OpenStreetMap contributors © CARTO',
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

/// Zoom in, zoom out and fit-all buttons for a map.
class MapZoomControls extends StatelessWidget {
  const MapZoomControls({super.key, required this.map, required this.onFit});

  final MapController map;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tooltip(
        message: label,
        child: Material(
          color: AppColors.card,
          shape: CircleBorder(side: BorderSide(color: AppColors.line)),
          elevation: 1,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, color: AppColors.ink, size: 22),
            ),
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
