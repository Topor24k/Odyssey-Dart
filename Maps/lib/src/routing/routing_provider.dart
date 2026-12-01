import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../models/walking_route.dart';
export '../models/walking_route.dart';

abstract class RoutingProvider {
  Future<RouteResult> route(LatLng from, LatLng to, TravelMode mode);
}

double haversineMetres(LatLng a, LatLng b) {
  const rad = math.pi / 180;
  final x =
      math.pow(math.sin((b.latitude - a.latitude) * rad / 2), 2) +
      math.cos(a.latitude * rad) *
          math.cos(b.latitude * rad) *
          math.pow(math.sin((b.longitude - a.longitude) * rad / 2), 2);
  return 6371000 * 2 * math.asin(math.sqrt(x.clamp(0, 1)));
}

class StraightLineProvider extends RoutingProvider {
  StraightLineProvider({
    this.notice = 'No road route (ferry/flight may be needed)',
  });
  final String notice;
  @override
  Future<RouteResult> route(LatLng from, LatLng to, TravelMode mode) async =>
      RouteResult(
        [from, to],
        haversineMetres(from, to),
        0,
        const [],
        0,
        0,
        mode: mode,
        isStraightLine: true,
        notice: notice,
        source: 'straight-line',
      );
}

class RouteApiFailure implements Exception {
  const RouteApiFailure(this.message);
  final String message;
}
