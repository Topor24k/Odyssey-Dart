import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

class MapZoomButtons extends StatelessWidget {
  const MapZoomButtons({super.key, required this.controller});
  final MapController controller;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bg = isLight ? Colors.white : cs.surface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final delta in [1.0, -1.0])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tooltip(
              message: delta > 0 ? 'Zoom in' : 'Zoom out',
              child: Material(
                color: bg,
                elevation: 1,
                shape: CircleBorder(
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    final camera = controller.camera;
                    controller.move(
                      camera.center,
                      (camera.zoom + delta).clamp(3, 16),
                    );
                  },
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      delta > 0 ? Icons.add : Icons.remove,
                      color: cs.onSurface,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface.withValues(alpha: 0.94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          '© MapTiler © OpenStreetMap contributors · Protomaps · GeoNames',
          style: TextStyle(fontSize: 11),
        ),
      ),
    );
  }
}
