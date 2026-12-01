import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class DrivingEdge {
  const DrivingEdge(this.from, this.to, this.metres, this.seconds, this.name);
  final int from, to;
  final double metres, seconds;
  final String name;
}

class DrivingGraph {
  DrivingGraph._(
    this.bounds,
    this.nodes,
    this.edges,
    this.forbidden,
    this.sample,
  );
  final LatLngBounds bounds;
  final List<LatLng> nodes, sample;
  final List<DrivingEdge> edges;
  final Map<int, Set<int>> forbidden;

  factory DrivingGraph.fromJson(Map<String, Object?> data) {
    if (data['schema'] != 1 || data['profile'] != 'car') {
      throw const FormatException('Unsupported local driving graph');
    }
    List<Object?> row(Object? value) => value as List<Object?>;
    double number(Object? value) {
      final n = (value as num).toDouble();
      if (!n.isFinite) throw const FormatException('Invalid driving number');
      return n;
    }

    int index(Object? value, int length) {
      final n = number(value);
      if (n < 0 || n >= length || n != n.truncateToDouble()) {
        throw const FormatException('Invalid graph index');
      }
      return n.toInt();
    }

    LatLng point(Object? value) {
      final r = row(value);
      final lat = number(r[0]), lng = number(r[1]);
      if (lat < -11 || lat > 29 || lng < 92 || lng > 141) {
        throw const FormatException('Driving point outside SEA');
      }
      return LatLng(lat, lng);
    }

    final b = row(data['bounds']).map(number).toList();
    if (b.length != 4 || b[0] >= b[2] || b[1] >= b[3]) {
      throw const FormatException('Invalid driving bounds');
    }
    final bounds = LatLngBounds(point([b[0], b[1]]), point([b[2], b[3]]));
    final nodes = row(data['nodes']).map(point).toList();
    if (nodes.isEmpty || nodes.any((p) => !bounds.contains(p))) {
      throw const FormatException('Invalid driving nodes');
    }
    final edges = <DrivingEdge>[];
    for (final value in row(data['edges'])) {
      final e = row(value);
      final metres = number(e[2]), seconds = number(e[3]);
      if (metres <= 0 || seconds <= 0 || e[4] is! String) {
        throw const FormatException('Invalid driving edge');
      }
      edges.add(
        DrivingEdge(
          index(e[0], nodes.length),
          index(e[1], nodes.length),
          metres,
          seconds,
          e[4] as String,
        ),
      );
    }
    if (edges.isEmpty) throw const FormatException('No driving edges');
    final forbidden = <int, Set<int>>{};
    for (final value in row(data['forbiddenTurns'])) {
      final r = row(value);
      final a = index(r[0], edges.length), b = index(r[1], edges.length);
      if (edges[a].to != edges[b].from) {
        throw const FormatException('Disconnected turn restriction');
      }
      (forbidden[a] ??= {}).add(b);
    }
    final sample = row(data['sample']).map(point).toList();
    if (sample.length != 2 || sample.any((p) => !bounds.contains(p))) {
      throw const FormatException('Invalid driving sample');
    }
    return DrivingGraph._(bounds, nodes, edges, forbidden, sample);
  }
}
