import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/map_config.dart';
import '../models/map_pin.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';

class RouteActions extends StatelessWidget {
  const RouteActions({super.key, required this.planner, required this.data});
  final RoutePlanner planner;
  final OfflineMapData data;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      TextButton.icon(
        icon: const Icon(Icons.bookmark_add_outlined),
        label: const Text('Save to trip'),
        onPressed: planner.to == null
            ? null
            : () async {
                try {
                  final to = planner.to!;
                  await data.savePin(
                    MapPin(
                      id: 'route:${DateTime.now().microsecondsSinceEpoch}',
                      name: to.name.length > 100
                          ? to.name.substring(0, 100)
                          : to.name,
                      point: to.point,
                    ),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Destination saved as a pin'),
                      ),
                    );
                  }
                } on Object {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Pin could not be saved. Try again.'),
                      ),
                    );
                  }
                }
              },
      ),
      if (planner.to != null && (planner.result?.isStraightLine ?? false))
        TextButton.icon(
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open in external maps'),
          onPressed: () async {
            try {
              final p = planner.to!.point;
              final opened = await launchUrl(
                MapConfig.externalDirections(p.latitude, p.longitude),
                mode: LaunchMode.externalApplication,
              );
              if (!opened) throw StateError('Unavailable');
            } on Object {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('External maps could not be opened.'),
                  ),
                );
              }
            }
          },
        ),
    ],
  );
}
