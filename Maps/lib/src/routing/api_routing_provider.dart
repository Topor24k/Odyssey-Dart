import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../config/map_config.dart';
import 'routing_provider.dart';
import 'route_cache.dart';
import 'routing_session.dart';
import 'route_geojson.dart';
import '../models/sea_region.dart';

class RoutingRateLimit {
  static final shared = RoutingRateLimit();
  final _times = <DateTime>[];
  DateTime? blockedUntil;
  void take() {
    final now = DateTime.now();
    _times.removeWhere((t) => now.difference(t) >= const Duration(minutes: 1));
    if ((blockedUntil?.isAfter(now) ?? false) || _times.length >= 30) {
      throw const RouteApiFailure('Directions limit reached');
    }
    _times.add(now);
  }
}

class ApiRoutingProvider extends RoutingProvider {
  ApiRoutingProvider({
    http.Client? client,
    this.baseUrl = MapConfig.routingBaseUrl,
    this.apiKey = MapConfig.routingApiKey,
    this.proxyUrl = MapConfig.routingProxyUrl,
    Future<String?> Function()? token,
    RoutingRateLimit? limiter,
    bool? enabled,
  }) : enabled = enabled ?? MapConfig.networkEnabled,
       token = token ?? currentRoutingToken,
       _providedClient = client,
       limiter = limiter ?? RoutingRateLimit.shared;
  static final shared = ApiRoutingProvider();
  final http.Client? _providedClient;
  late final http.Client client = _providedClient ?? http.Client();
  final bool enabled;
  final String baseUrl, apiKey, proxyUrl;
  final Future<String?> Function()? token;
  final RoutingRateLimit limiter;
  final _pending = <String, Future<RouteResult>>{};
  bool get isConfigured =>
      proxyUrl.isNotEmpty || (baseUrl.isNotEmpty && apiKey.isNotEmpty);
  @override
  Future<RouteResult> route(LatLng from, LatLng to, TravelMode mode) {
    final key = routeCacheKey(from, to, mode);
    return _pending.putIfAbsent(key, () async {
      try {
        return await _request(from, to, mode);
      } finally {
        _pending.remove(key);
      }
    });
  }

  Future<RouteResult> _request(LatLng from, LatLng to, TravelMode mode) async {
    if (!odysseySeaBounds.contains(from) || !odysseySeaBounds.contains(to)) {
      throw const RouteApiFailure('Choose locations within Southeast Asia.');
    }
    if (!enabled) {
      throw const RouteApiFailure('Offline: straight-line estimate');
    }
    if (!isConfigured) {
      throw const RouteApiFailure(
        'Online road routing is not configured. Set ROUTING_PROXY_URL or ROUTING_BASE_URL and ROUTING_API_KEY.',
      );
    }
    final profile = mode == TravelMode.walk ? 'foot-walking' : 'driving-car';
    final uri = Uri.parse(
      proxyUrl.isNotEmpty
          ? proxyUrl
          : '${baseUrl.replaceFirst(RegExp(r"/+$"), "")}/v2/directions/$profile/geojson',
    );
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            ['localhost', '127.0.0.1'].contains(uri.host))) {
      throw const RouteApiFailure('Directions requires a secure URL');
    }
    if (proxyUrl.isEmpty && uri.host != MapConfig.currentRoutingHost) {
      throw const RouteApiFailure('Use the current OpenRouteService host');
    }
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (proxyUrl.isNotEmpty) {
      final jwt = await token?.call();
      if (jwt != null && jwt.isNotEmpty) {
        headers['Authorization'] = 'Bearer $jwt';
      }
    } else {
      headers['Authorization'] = apiKey;
    }
    limiter.take();
    late final http.Response response;
    try {
      response = await client
          .post(
            uri,
            headers: headers,
            body: jsonEncode({
              'coordinates': [
                [from.longitude, from.latitude],
                [to.longitude, to.latitude],
              ],
              if (proxyUrl.isNotEmpty) 'profile': profile,
              'instructions': true,
            }),
          )
          .timeout(const Duration(seconds: 12));
    } on Object {
      throw const RouteApiFailure(
        'Could not reach road routing service — straight-line estimate',
      );
    }
    if ([403, 429].contains(response.statusCode)) {
      limiter.blockedUntil = DateTime.now().add(const Duration(minutes: 1));
      throw const RouteApiFailure('Directions limit reached');
    }
    if (response.statusCode == 401) {
      throw const RouteApiFailure('Sign in or check routing credentials');
    }
    Map<String, Object?>? raw;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, Object?>) raw = decoded;
    } on Object {
      raw = null;
    }
    final errorCode = (raw?['error'] as Map<String, Object?>?)?['code'];
    if (errorCode == 2009 || errorCode == 2010 || response.statusCode == 404) {
      throw const RouteApiFailure('No road route (ferry/flight may be needed)');
    }
    if (response.statusCode != 200 || raw == null) {
      throw const RouteApiFailure('Road directions unavailable');
    }
    return parseRouteGeoJson(raw, mode);
  }
}
