import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../theme/odyssey_theme.dart';

/// Southeast Asia, for fitting the whole region on screen.
final seaRegion = LatLngBounds(
  const LatLng(-10.5, 94.0),
  const LatLng(24.5, 125.0),
);

/// OpenStreetMap tiles tinted to the Lime & Ink palette: a quiet mint-grey
/// map in light mode, a dark one in dark mode, so lime pins stand out. For
/// a public release, use a tile provider with an API key — OSM's servers
/// are not meant for app traffic.
class PosterTiles extends StatelessWidget {
  const PosterTiles({super.key});

  // Luminance, stretched so water reads darker than land.
  static const _light = ColorFilter.matrix([
    0.319, 1.073, 0.108, 0, -140, //
    0.319, 1.073, 0.108, 0, -135,
    0.319, 1.073, 0.108, 0, -146,
    0, 0, 0, 1, 0,
  ]);

  // Luminance inverted: land goes near-black, labels go light.
  static const _dark = ColorFilter.matrix([
    -0.19, -0.639, -0.065, 0, 244, //
    -0.19, -0.639, -0.065, 0, 248,
    -0.19, -0.639, -0.065, 0, 238,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: AppColors.isDark ? _dark : _light,
      child: TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.example.odyssey',
        // Maps can be built while hidden in a tab; faded-in tiles that load
        // then never finish fading, so show them as soon as they arrive.
        tileDisplay: const TileDisplay.instantaneous(),
      ),
    );
  }
}

/// The map's background before tiles load.
Color get mapWater =>
    AppColors.isDark ? const Color(0xFF15170F) : const Color(0xFFA1A69B);

/// The tile attribution OSM asks for.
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
        '© OpenStreetMap contributors',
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
