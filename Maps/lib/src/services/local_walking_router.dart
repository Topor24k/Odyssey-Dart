import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../models/walking_route.dart';
import 'offline_assets.dart';
import 'path_queue.dart';

abstract interface class RoutingService {
  Future<WalkingRoute> route(RouteEndpoint from, RouteEndpoint to);
}

class LocalWalkingRouter implements RoutingService {
  LocalWalkingRouter(this.assets);
  final OfflineAssets assets;
  Future<Map<String, Object?>>? _graph;
  Future<Map<String, Object?>> graph() => _graph ??= _load();
  Future<Map<String, Object?>> _load() async {
    try {
      final prefix = assets.prefix.replaceFirst(
        'assets/offline/',
        'assets/atlas/',
      );
      return jsonDecode(
            await assets.bundle.loadString(
              '${prefix}pilot_walk.json',
              cache: false,
            ),
          )
          as Map<String, Object?>;
    } on Object {
      _graph = null;
      rethrow;
    }
  }

  @override
  Future<WalkingRoute> route(RouteEndpoint from, RouteEndpoint to) async {
    if (!walkingPilotBounds.contains(from.point) ||
        !walkingPilotBounds.contains(to.point)) {
      throw const RoutingFailure(
        'Both locations must be inside the Intramuros walking pilot.',
      );
    }
    final data = await graph();
    return compute(findWalkingPath, (data, from.point, to.point));
  }
}

WalkingRoute findWalkingPath((Map<String, Object?>, LatLng, LatLng) request) {
  final (data, from, to) = request;
  final points = (data['nodes'] as List<Object?>).map((n) {
    final row = n as List<Object?>;
    return LatLng((row[0] as num).toDouble(), (row[1] as num).toDouble());
  }).toList();
  final edges = (data['edges'] as List<Object?>).cast<List<Object?>>();
  final outgoing = <int, List<List<Object?>>>{};
  for (final edge in edges) {
    (outgoing[(edge[0] as num).toInt()] ??= []).add(edge);
  }
  const distance = Distance();
  (int, double) nearest(LatLng p) {
    var best = -1;
    var metres = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final d = distance(p, points[i]);
      if (d < metres) {
        metres = d;
        best = i;
      }
    }
    if (best < 0 || metres > 80) {
      throw const RoutingFailure(
        'Choose a point within 80 m of a mapped public walking way.',
      );
    }
    return (best, metres);
  }

  final start = nearest(from), end = nearest(to);
  if (start.$1 == end.$1) {
    throw const RoutingFailure(
      'Choose locations farther apart on the walking network.',
    );
  }
  final costs = <int, double>{start.$1: 0};
  final previous = <int, List<Object?>>{};
  final queue = PathQueue()..add((0, start.$1));
  while (queue.isNotEmpty) {
    final (cost, node) = queue.remove();
    if (cost != costs[node]) continue;
    if (node == end.$1) break;
    for (final edge in outgoing[node] ?? <List<Object?>>[]) {
      final next = (edge[1] as num).toInt();
      final candidate = cost + (edge[2] as num).toDouble();
      if (candidate < (costs[next] ?? double.infinity)) {
        costs[next] = candidate;
        previous[next] = edge;
        queue.add((candidate, next));
      }
    }
  }
  if (!previous.containsKey(end.$1)) {
    throw const RoutingFailure(
      'No connected public walking route was found in this snapshot.',
    );
  }
  final path = <List<Object?>>[];
  var node = end.$1;
  while (node != start.$1) {
    final edge = previous[node]!;
    path.add(edge);
    node = (edge[0] as num).toInt();
  }
  final ordered = path.reversed.toList();
  var metres = 0.0, seconds = 0.0;
  final segments = <(String, double)>[];
  for (final edge in ordered) {
    final d = (edge[2] as num).toDouble();
    metres += d;
    seconds += (edge[3] as num).toDouble();
    final name = edge[4] as String;
    if (segments.isNotEmpty && segments.last.$1 == name) {
      final last = segments.removeLast();
      segments.add((name, last.$2 + d));
    } else {
      segments.add((name, d));
    }
  }
  return WalkingRoute(
    List.unmodifiable([
      points[start.$1],
      for (final e in ordered) points[(e[1] as num).toInt()],
    ]),
    metres,
    seconds,
    List.unmodifiable(segments),
    start.$2,
    end.$2,
  );
}
