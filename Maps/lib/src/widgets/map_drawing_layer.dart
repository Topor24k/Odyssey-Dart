import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../services/map_drawing.dart';

class MapDrawingLayer extends StatelessWidget {
  const MapDrawingLayer({super.key, required this.drawing});
  final MapDrawingController drawing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: drawing,
      builder: (context, _) {
        final all = [
          ...drawing.shapes,
          if (drawing.activeDraft != null) drawing.activeDraft!,
        ];
        return Stack(
          children: [
            PolygonLayer(
              polygons: [
                for (final s in all)
                  if (s.kind == DrawGeometryKind.polygon &&
                      s.points.length >= 3)
                    Polygon(
                      points: s.points,
                      color: cs.primary.withValues(alpha: 0.28),
                      borderColor: cs.secondary,
                      borderStrokeWidth: 2.5,
                    ),
              ],
            ),
            PolylineLayer(
              polylines: [
                for (final s in all)
                  if (s.kind == DrawGeometryKind.polyline &&
                      s.points.length >= 2) ...[
                    Polyline(
                      points: s.points,
                      strokeWidth: 6.5,
                      color: cs.secondary,
                    ),
                    Polyline(
                      points: s.points,
                      strokeWidth: 3.5,
                      color: cs.primary,
                    ),
                  ],
              ],
            ),
            if (drawing.draft.isNotEmpty)
              MarkerLayer(
                markers: [
                  for (final p in drawing.draft)
                    Marker(
                      point: p,
                      width: 14,
                      height: 14,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: cs.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.secondary, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Compact floating toolbar shown when Geometry Drawing mode is active.
class MapDrawingToolbar extends StatelessWidget {
  const MapDrawingToolbar({super.key, required this.drawing});
  final MapDrawingController drawing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return ListenableBuilder(
      listenable: drawing,
      builder: (context, _) {
        if (!drawing.drawing) return const SizedBox.shrink();
        final draft = drawing.activeDraft;
        final canFinish =
            draft != null &&
            draft.points.length >=
                (drawing.kind == DrawGeometryKind.polygon ? 3 : 2);
        final metric = draft == null || draft.points.length < 2
            ? 'Tap map to add vertices'
            : drawing.kind == DrawGeometryKind.polygon &&
                  draft.points.length >= 3
            ? 'Area ${formatArea(draft.areaSqMetres)} · Perimeter ${formatDistance(draft.lengthMetres)}'
            : 'Length ${formatDistance(draft.lengthMetres)}';

        final isLight = theme.brightness == Brightness.light;
        return Material(
          color: isLight ? Colors.white : cs.surface,
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('Line'),
                      selected: drawing.kind == DrawGeometryKind.polyline,
                      selectedColor: cs.primary,
                      labelStyle: TextStyle(
                        color: drawing.kind == DrawGeometryKind.polyline
                            ? cs.onPrimary
                            : cs.onSurface,
                        fontSize: 12,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: (_) =>
                          drawing.setKind(DrawGeometryKind.polyline),
                    ),
                    ChoiceChip(
                      label: const Text('Polygon'),
                      selected: drawing.kind == DrawGeometryKind.polygon,
                      selectedColor: cs.primary,
                      labelStyle: TextStyle(
                        color: drawing.kind == DrawGeometryKind.polygon
                            ? cs.onPrimary
                            : cs.onSurface,
                        fontSize: 12,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: (_) =>
                          drawing.setKind(DrawGeometryKind.polygon),
                    ),
                    IconButton(
                      tooltip: 'Undo vertex',
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      onPressed: drawing.draft.isEmpty ? null : drawing.undo,
                    ),
                    IconButton(
                      tooltip: 'Clear drawings',
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed:
                          drawing.draft.isEmpty && drawing.shapes.isEmpty
                          ? null
                          : drawing.clearAll,
                    ),
                    FilledButton(
                      onPressed: canFinish ? drawing.finish : null,
                      child: const Text('Done'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(metric, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        );
      },
    );
  }
}
