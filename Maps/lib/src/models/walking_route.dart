import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';

enum TravelMode { walk, drive, motorcycle }

class RouteEndpoint {
  const RouteEndpoint(this.name, this.point);
  final String name;
  final LatLng point;
}

class WalkingRoute {
  const WalkingRoute(
    this.points,
    this.metres,
    this.seconds,
    this.segments,
    this.startOffset,
    this.endOffset, {
    this.mode = TravelMode.walk,
    this.isStraightLine = false,
    this.notice,
    this.source = 'local',
  });
  final List<LatLng> points;
  final double metres, seconds, startOffset, endOffset;
  final List<(String, double)> segments;
  final TravelMode mode;
  final bool isStraightLine;
  final String? notice;
  final String source;
}

typedef RouteResult = WalkingRoute;

class RoutingFailure implements Exception {
  const RoutingFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

final walkingPilotBounds = LatLngBounds(
  const LatLng(14.579, 120.967),
  const LatLng(14.598, 120.985),
);
