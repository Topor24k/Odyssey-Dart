import 'package:latlong2/latlong.dart';
import '../models/walking_route.dart';
import 'local_driving_router.dart';
import 'local_walking_router.dart';
import 'offline_assets.dart';

/// Owns lazy local graphs; changing mode never calls a hosted routing service.
class LocalRouteServices {
  LocalRouteServices(this.assets);
  final OfflineAssets assets;
  LocalWalkingRouter? _walking;
  LocalDrivingRouter? _driving;
  LocalWalkingRouter get walking => _walking ??= LocalWalkingRouter(assets);
  LocalDrivingRouter get driving => _driving ??= LocalDrivingRouter(assets);
  RoutingService forMode(TravelMode mode) =>
      mode != TravelMode.walk ? driving : walking;
  Future<List<LatLng>> sample(TravelMode mode) async {
    if (mode != TravelMode.walk) return (await driving.graph()).sample;
    final data = await walking.graph();
    return [
      for (final row in (data['sample'] as List<Object?>).cast<List<Object?>>())
        LatLng((row[0] as num).toDouble(), (row[1] as num).toDouble()),
    ];
  }
}
