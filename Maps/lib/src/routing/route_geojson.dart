import 'package:latlong2/latlong.dart';
import 'routing_provider.dart';

RouteResult parseRouteGeoJson(Map<String, Object?> raw, TravelMode mode) {
  final features = raw['features'] as List<Object?>;
  if (features.isEmpty) {
    throw const RouteApiFailure('No road route (ferry/flight may be needed)');
  }
  final feature = features.first as Map<String, Object?>;
  final geometry = feature['geometry'] as Map<String, Object?>;
  if (geometry['type'] != 'LineString') {
    throw const FormatException('Invalid route geometry');
  }
  final points = (geometry['coordinates'] as List<Object?>).map((v) {
    final xy = v as List<Object?>;
    final p = LatLng((xy[1] as num).toDouble(), (xy[0] as num).toDouble());
    if (!p.latitude.isFinite ||
        !p.longitude.isFinite ||
        p.latitude.abs() > 90 ||
        p.longitude.abs() > 180) {
      throw const FormatException('Invalid route point');
    }
    return p;
  }).toList();
  final properties = feature['properties'] as Map<String, Object?>;
  final summary = properties['summary'] as Map<String, Object?>;
  final metres = (summary['distance'] as num).toDouble(),
      seconds = (summary['duration'] as num).toDouble();
  if (points.length < 2 ||
      !metres.isFinite ||
      metres < 0 ||
      !seconds.isFinite ||
      seconds < 0) {
    throw const FormatException('Invalid route');
  }
  return RouteResult(
    points,
    metres,
    seconds,
    const [],
    0,
    0,
    mode: mode,
    source: 'api',
    notice: mode == TravelMode.motorcycle
        ? 'Motorcycle approx. — uses car roads; motorcycle restrictions may differ.'
        : null,
  );
}
