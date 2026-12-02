import 'package:flutter/material.dart';
import '../services/route_planner.dart';
import '../services/offline_map_data.dart';
import 'directions_panel.dart';

double _top(BuildContext context, double controlsTop) => controlsTop + 114;

List<Widget> routeOverlays(
  BuildContext context,
  RoutePlanner planner,
  OfflineMapData data,
  double controlsTop,
) => [
  if (planner.opened && planner.pickingStart == null)
    Positioned(
      top: _top(context, controlsTop),
      left: 16,
      right: 80,
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 360,
            maxHeight:
                // Ends above the map info button, which sits 90 px up
                // while directions are open.
                (MediaQuery.sizeOf(context).height -
                        _top(context, controlsTop) -
                        140)
                    .clamp(120, 650),
          ),
          child: DirectionsPanel(planner: planner, data: data),
        ),
      ),
    ),
  if (planner.pickingStart != null)
    Positioned(
      top: _top(context, controlsTop),
      left: 16,
      right: 80,
      child: Material(
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          title: Text(
            planner.pickingStart! ? 'Tap map to set From' : 'Tap map to set To',
          ),
          trailing: IconButton(
            tooltip: 'Cancel map selection',
            onPressed: planner.cancelPick,
            icon: const Icon(Icons.close),
          ),
        ),
      ),
    ),
];
