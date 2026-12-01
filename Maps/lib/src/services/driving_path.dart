import 'package:latlong2/latlong.dart';
import '../models/driving_graph.dart';
import '../models/walking_route.dart';
import 'path_queue.dart';

/// Edge states preserve the incoming road when evaluating turn restrictions.
WalkingRoute findDrivingPath((DrivingGraph, LatLng, LatLng) request) {
  final (graph, from, to) = request;
  if (!graph.bounds.contains(from) || !graph.bounds.contains(to)) {
    throw const RoutingFailure(
      'Both locations must be inside the installed Intramuros driving pilot. Full-country driving data is not installed.',
    );
  }
  const distance = Distance();
  (int, double) nearest(LatLng p) {
    var node = -1, metres = double.infinity;
    for (var i = 0; i < graph.nodes.length; i++) {
      final d = distance(p, graph.nodes[i]);
      if (d < metres) {
        node = i;
        metres = d;
      }
    }
    if (node < 0 || metres > 80) {
      throw const RoutingFailure(
        'Choose a point within 80 m of an installed public driving road.',
      );
    }
    return (node, metres);
  }

  final start = nearest(from), end = nearest(to);
  if (start.$1 == end.$1) {
    throw const RoutingFailure(
      'Choose locations farther apart on the driving network.',
    );
  }
  final outgoing = <int, List<int>>{};
  for (var i = 0; i < graph.edges.length; i++) {
    (outgoing[graph.edges[i].from] ??= []).add(i);
  }
  final costs = <int, double>{-1: 0};
  final parents = <int, int>{};
  final queue = PathQueue()..add((0, -1));
  int? last;
  while (queue.isNotEmpty) {
    final (cost, previous) = queue.remove();
    if (cost != costs[previous]) continue;
    final node = previous < 0 ? start.$1 : graph.edges[previous].to;
    if (node == end.$1) {
      last = previous;
      break;
    }
    for (final next in outgoing[node] ?? <int>[]) {
      final edge = graph.edges[next];
      if ((graph.forbidden[previous]?.contains(next) ?? false) ||
          (previous >= 0 && edge.to == graph.edges[previous].from)) {
        continue;
      }
      final candidate = cost + edge.seconds;
      if (candidate < (costs[next] ?? double.infinity)) {
        costs[next] = candidate;
        parents[next] = previous;
        queue.add((candidate, next));
      }
    }
  }
  if (last == null) {
    throw const RoutingFailure(
      'No connected legal driving route was found in the installed snapshot.',
    );
  }
  final reverse = <DrivingEdge>[];
  for (var state = last; state >= 0; state = parents[state]!) {
    reverse.add(graph.edges[state]);
  }
  var metres = 0.0, seconds = 0.0;
  final segments = <(String, double)>[],
      points = <LatLng>[graph.nodes[start.$1]];
  for (final e in reverse.reversed) {
    metres += e.metres;
    seconds += e.seconds;
    points.add(graph.nodes[e.to]);
    if (segments.isNotEmpty && segments.last.$1 == e.name) {
      final prior = segments.removeLast();
      segments.add((e.name, prior.$2 + e.metres));
    } else {
      segments.add((e.name, e.metres));
    }
  }
  return WalkingRoute(
    List.unmodifiable(points),
    metres,
    seconds,
    List.unmodifiable(segments),
    start.$2,
    end.$2,
    mode: TravelMode.drive,
  );
}
