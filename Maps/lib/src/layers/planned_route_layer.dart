import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../services/route_planner.dart';

class PlannedRouteLayer extends StatelessWidget {
  const PlannedRouteLayer({super.key, required this.planner});
  final RoutePlanner planner;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final route = planner.result;
    final isStraight = route?.isStraightLine ?? false;

    return Stack(
      children: [
        if (route != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: route.points,
                strokeWidth: isStraight ? 6 : 8.5,
                pattern: isStraight
                    ? StrokePattern.dashed(segments: [8, 6])
                    : const StrokePattern.solid(),
                color: isStraight ? cs.surface : cs.secondary,
              ),
              Polyline(
                points: route.points,
                strokeWidth: isStraight ? 3 : 4.5,
                pattern: isStraight
                    ? StrokePattern.dashed(segments: [8, 6])
                    : const StrokePattern.solid(),
                color: isStraight ? cs.outline : cs.primary,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            for (final entry in [
              (planner.from, Icons.trip_origin, 'From'),
              (planner.to, Icons.flag_rounded, 'To'),
            ])
              if (entry.$1 != null)
                Marker(
                  point: entry.$1!.point,
                  width: 38,
                  height: 38,
                  child: Tooltip(
                    message: '${entry.$3}: ${entry.$1!.name}',
                    child: Material(
                      color: cs.secondary,
                      shape: CircleBorder(
                        side: BorderSide(color: cs.surface, width: 2),
                      ),
                      elevation: 3,
                      child: Icon(entry.$2, size: 20, color: cs.primary),
                    ),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}
