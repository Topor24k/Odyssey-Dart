import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/driving_graph.dart';
import '../models/walking_route.dart';
import 'driving_path.dart';
import 'local_walking_router.dart';
import 'offline_assets.dart';

class LocalDrivingRouter implements RoutingService {
  LocalDrivingRouter(this.assets);
  final OfflineAssets assets;
  Future<DrivingGraph>? _graph;
  Future<DrivingGraph> graph() => _graph ??= _load();
  Future<DrivingGraph> _load() async {
    try {
      final prefix = assets.prefix.replaceFirst(
        'assets/offline/',
        'assets/atlas/',
      );
      final raw =
          jsonDecode(
                await assets.bundle.loadString(
                  '${prefix}pilot_drive.json',
                  cache: false,
                ),
              )
              as Map<String, Object?>;
      return DrivingGraph.fromJson(raw);
    } on Object {
      _graph = null;
      rethrow;
    }
  }

  @override
  Future<WalkingRoute> route(RouteEndpoint from, RouteEndpoint to) async =>
      compute(findDrivingPath, (await graph(), from.point, to.point));
}
