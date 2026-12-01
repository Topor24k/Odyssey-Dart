import 'package:latlong2/latlong.dart';
import '../services/local_route_services.dart';
import 'api_routing_provider.dart';
import 'route_cache.dart';
import 'routing_provider.dart';

class HybridRoutingProvider extends RoutingProvider {
  HybridRoutingProvider({
    required this.local,
    RoutingProvider? api,
    RouteCache? cache,
  }) : api = api ?? ApiRoutingProvider.shared,
       cache = cache ?? RouteCache.shared;
  final RoutingProvider local, api;
  final RouteCache cache;
  bool get isOnlineConfigured =>
      api is ApiRoutingProvider ? (api as ApiRoutingProvider).isConfigured : true;
  @override
  Future<RouteResult> route(LatLng from, LatLng to, TravelMode mode) async {
    final inPilot =
        walkingPilotBounds.contains(from) && walkingPilotBounds.contains(to);
    if (inPilot) {
      try {
        return await local.route(from, to, mode);
      } on Object {
        /* Try the road API next. */
      }
    }
    final key = routeCacheKey(from, to, mode);
    final hit = await cache.get(key);
    if (hit != null) return hit;
    try {
      final result = await api.route(from, to, mode);
      await cache.put(key, result);
      return result;
    } on RouteApiFailure catch (e) {
      return StraightLineProvider(notice: e.message).route(from, to, mode);
    } on Object {
      return StraightLineProvider(
        notice: 'Road directions unavailable — straight-line estimate',
      ).route(from, to, mode);
    }
  }
}

class LocalPilotProvider extends RoutingProvider {
  LocalPilotProvider(this.services);
  final LocalRouteServices services;
  @override
  Future<RouteResult> route(LatLng from, LatLng to, TravelMode mode) async {
    final result = await services
        .forMode(mode)
        .route(RouteEndpoint('From', from), RouteEndpoint('To', to));
    return RouteResult(
      result.points,
      result.metres,
      result.seconds,
      result.segments,
      result.startOffset,
      result.endOffset,
      mode: mode,
      notice: mode == TravelMode.motorcycle
          ? 'Motorcycle approx. — uses car roads; motorcycle restrictions may differ.'
          : null,
    );
  }
}
