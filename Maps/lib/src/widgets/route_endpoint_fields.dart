import 'package:flutter/material.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';
import 'endpoint_search.dart';

class RouteEndpointFields extends StatelessWidget {
  const RouteEndpointFields({
    super.key,
    required this.planner,
    required this.data,
  });
  final RoutePlanner planner;
  final OfflineMapData data;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.trip_origin),
        title: const Text('From'),
        subtitle: Text(planner.from?.name ?? 'Choose starting point'),
        onTap: () => chooseEndpoint(context, data, planner, true),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          tooltip: 'Swap From and To',
          onPressed: planner.swap,
          icon: const Icon(Icons.swap_vert),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.flag_outlined),
        title: const Text('To'),
        subtitle: Text(planner.to?.name ?? 'Choose destination'),
        onTap: () => chooseEndpoint(context, data, planner, false),
      ),
    ],
  );
}
