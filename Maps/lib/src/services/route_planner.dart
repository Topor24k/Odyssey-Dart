import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';
import 'offline_assets.dart';
import 'local_route_services.dart';
import 'route_camera.dart';
import '../models/sea_region.dart';
import '../routing/api_routing_provider.dart';
import '../routing/hybrid_routing_provider.dart';
import '../routing/routing_provider.dart';

class RoutePlanner extends ChangeNotifier {
  RoutePlanner(this.assets, this.map, {this.provider});
  final RoutingProvider? provider;
  HybridRoutingProvider? _hybrid;
  RoutingProvider get resolver =>
      provider ??
      (_hybrid ??= HybridRoutingProvider(local: LocalPilotProvider(services)));
  bool get onlineRoutingConfigured {
    final r = resolver;
    if (r is HybridRoutingProvider) return r.isOnlineConfigured;
    if (r is ApiRoutingProvider) return r.isConfigured;
    return true;
  }
  final OfflineAssets Function() assets;
  final MapController map;
  RouteEndpoint? from, to;
  WalkingRoute? result;
  bool opened = false, busy = false, _disposed = false;
  bool? pickingStart;
  String? error;
  TravelMode mode = TravelMode.walk;
  bool get isDriving => mode != TravelMode.walk;
  int _request = 0;
  LocalRouteServices? _services;
  LocalRouteServices get services => _services ??= LocalRouteServices(assets());
  void setMode(TravelMode value) {
    if (mode == value) return;
    mode = value;
    pickingStart = null;
    _invalidate();
  }

  void open() {
    opened = true;
    notifyListeners();
  }

  void close() {
    _request++;
    busy = false;
    opened = false;
    pickingStart = null;
    notifyListeners();
  }

  void setEndpoint(bool start, RouteEndpoint value) {
    if (start) {
      from = value;
    } else {
      to = value;
    }
    opened = true;
    pickingStart = null;
    _invalidate();
  }

  void swap() {
    final old = from;
    from = to;
    to = old;
    _invalidate();
  }

  void pickOnMap(bool start) {
    pickingStart = start;
    notifyListeners();
  }

  void cancelPick() {
    pickingStart = null;
    notifyListeners();
  }

  bool consumeTap(LatLng point) {
    if (pickingStart == null) return false;
    setEndpoint(pickingStart!, RouteEndpoint('Map selection', point));
    return true;
  }

  void _invalidate({String? message}) {
    _request++;
    busy = false;
    result = null;
    error = message;
    notifyListeners();
  }

  void showCoverage() => map.fitCamera(
    CameraFit.bounds(
      bounds: walkingPilotBounds,
      padding: routeFitPadding(map),
      maxZoom: 16,
    ),
  );
  Future<void> sample() async {
    final ticket = ++_request;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final points = await services.sample(mode);
      if (_disposed || ticket != _request) return;
      from = RouteEndpoint('Sample start', points[0]);
      to = RouteEndpoint('Sample destination', points[1]);
      opened = true;
      await calculate();
    } on Object {
      if (!_disposed && ticket == _request) {
        busy = false;
        error = 'The local routing pilot could not be opened.';
        notifyListeners();
      }
    }
  }

  Future<void> calculate() async {
    if (from == null || to == null || _disposed) return;
    if (!odysseySeaBounds.contains(from!.point) ||
        !odysseySeaBounds.contains(to!.point)) {
      error = 'Choose locations within Southeast Asia.';
      notifyListeners();
      return;
    }
    final ticket = ++_request;
    busy = true;
    result = null;
    error = null;
    notifyListeners();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (_disposed || ticket != _request) return;
      final next = await resolver.route(from!.point, to!.point, mode);
      if (_disposed || ticket != _request) return;
      result = next;
      map.fitCamera(
        CameraFit.coordinates(
          coordinates: next.points,
          padding: routeFitPadding(map),
          maxZoom: 16,
        ),
      );
    } on RoutingFailure catch (failure) {
      if (!_disposed && ticket == _request) error = failure.message;
    } on Object {
      if (!_disposed && ticket == _request) {
        error = 'Directions could not be calculated. Try again.';
      }
    } finally {
      if (!_disposed && ticket == _request) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    super.dispose();
  }
}
