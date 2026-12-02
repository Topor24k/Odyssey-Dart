import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/routing/route_cache.dart';

class FakeRouter extends RoutingProvider {
  FakeRouter(this.name, {this.fail = false});
  final String name;
  final bool fail;
  int calls = 0;
  @override
  Future<RouteResult> route(LatLng a, LatLng b, TravelMode mode) async {
    calls++;
    if (fail) throw StateError('No route');
    return RouteResult(
      [a, b],
      123,
      20,
      const [],
      0,
      0,
      mode: mode,
      source: name,
    );
  }
}

const from = LatLng(14.590, 120.973),
    to = LatLng(14.591, 120.974),
    outside = LatLng(10, 106);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('haversine agrees with known equatorial distance and symmetry', () {
    expect(
      haversineMetres(const LatLng(0, 0), const LatLng(0, 1)),
      closeTo(111194.927, 1),
    );
    expect(haversineMetres(from, to), haversineMetres(to, from));
    expect(haversineMetres(from, from), 0);
  });
  test('rounded cache keys, TTL, LRU and persisted reload', () async {
    var now = DateTime.utc(2026, 12, 1);
    final cache = RouteCache(clock: () => now, capacity: 2);
    final key = routeCacheKey(from, to, TravelMode.drive);
    expect(
      key,
      routeCacheKey(const LatLng(14.590001, 120.973001), to, TravelMode.drive),
    );
    expect(key, isNot(routeCacheKey(to, from, TravelMode.drive)));
    final route = await FakeRouter('api').route(from, to, TravelMode.drive);
    await cache.put(key, route);
    expect((await RouteCache(clock: () => now).get(key))?.metres, 123);
    await cache.put('second', route);
    await cache.get(key);
    await cache.put('third', route);
    expect(await cache.get('second'), isNull);
    now = now.add(const Duration(days: 7));
    expect(await cache.get(key), isNull);
  });
  test('resolver uses local, then API, then labelled straight line', () async {
    final local = FakeRouter('local'), api = FakeRouter('api');
    final resolver = HybridRoutingProvider(
      local: local,
      api: api,
      cache: RouteCache(persist: false),
    );
    expect((await resolver.route(from, to, TravelMode.walk)).source, 'local');
    expect(api.calls, 0);
    expect(
      (await resolver.route(from, outside, TravelMode.drive)).source,
      'api',
    );
    expect(local.calls, 1);
    await resolver.route(from, outside, TravelMode.drive);
    expect(api.calls, 1);
    final failed = HybridRoutingProvider(
      local: FakeRouter('local', fail: true),
      api: FakeRouter('api', fail: true),
      cache: RouteCache(persist: false),
    );
    final result = await failed.route(from, to, TravelMode.walk);
    expect(result.isStraightLine, isTrue);
    expect(result.seconds, 0);
  });
  for (final code in [403, 429]) {
    test('$code falls back with Directions limit reached', () async {
      final api = ApiRoutingProvider(
        enabled: true,
        baseUrl: 'https://api.heigit.org',
        apiKey: 'test-only',
        limiter: RoutingRateLimit(),
        client: MockClient((_) async => http.Response('{}', code)),
      );
      final r = await HybridRoutingProvider(
        local: FakeRouter('local', fail: true),
        api: api,
        cache: RouteCache(persist: false),
      ).route(from, outside, TravelMode.drive);
      expect(r.isStraightLine, isTrue);
      expect(r.notice, 'Directions limit reached');
    });
  }
  test(
    'API follows GeoJSON road geometry, deduplicates requests, motorcycle uses car profile',
    () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        expect(request.url.path, '/v2/directions/driving-car/geojson');
        expect(
          (jsonDecode(request.body) as Map<String, Object?>)['coordinates'],
          [
            [120.973, 14.59],
            [106.0, 10.0],
          ],
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'type': 'LineString',
                  'coordinates': [
                    [120.973, 14.59],
                    [120.98, 14.58],
                    [106, 10],
                  ],
                },
                'properties': {
                  'summary': {'distance': 10000, 'duration': 1000},
                },
              },
            ],
          }),
          200,
        );
      });
      final api = ApiRoutingProvider(
        enabled: true,
        baseUrl: 'https://api.heigit.org',
        apiKey: 'test-only',
        // Direct mode: the app's default is the Supabase proxy.
        proxyUrl: '',
        client: client,
        limiter: RoutingRateLimit(),
      );
      final results = await Future.wait([
        api.route(from, outside, TravelMode.motorcycle),
        api.route(from, outside, TravelMode.motorcycle),
      ]);
      expect(calls, 1);
      expect(results.first.points.length, 3);
      expect(results.first.isStraightLine, isFalse);
      expect(results.first.notice, contains('approx.'));
    },
  );
  test('client rate limit prevents request 31', () {
    final limiter = RoutingRateLimit();
    for (var i = 0; i < 30; i++) {
      limiter.take();
    }
    expect(limiter.take, throwsA(isA<RouteApiFailure>()));
  });
  test(
    'missing routing config returns actionable straight-line fallback with no ETA',
    () async {
      final api = ApiRoutingProvider(
        enabled: true,
        baseUrl: '',
        apiKey: '',
        proxyUrl: '',
        limiter: RoutingRateLimit(),
      );
      expect(api.isConfigured, isFalse);
      final r = await HybridRoutingProvider(
        local: FakeRouter('local', fail: true),
        api: api,
        cache: RouteCache(persist: false),
      ).route(from, outside, TravelMode.drive);
      expect(r.isStraightLine, isTrue);
      expect(r.seconds, 0);
      expect(r.notice, contains('ROUTING_PROXY_URL'));
    },
  );
  test(
    'disconnected island / ORS 2009 returns labelled straight-line with no ETA',
    () async {
      final api = ApiRoutingProvider(
        enabled: true,
        baseUrl: 'https://api.heigit.org',
        apiKey: 'test-only',
        limiter: RoutingRateLimit(),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'code': 2009, 'message': 'Route could not be found'},
            }),
            404,
          ),
        ),
      );
      final r =
          await HybridRoutingProvider(
            local: FakeRouter('local', fail: true),
            api: api,
            cache: RouteCache(persist: false),
          ).route(
            const LatLng(14.5995, 120.9842),
            const LatLng(10.3157, 123.8854),
            TravelMode.drive,
          );
      expect(r.isStraightLine, isTrue);
      expect(r.seconds, 0);
      expect(r.notice, 'No road route (ferry/flight may be needed)');
    },
  );
  test('MapConfig.tiles adapts to light, dark, and satellite styles', () {
    expect(MapConfig.tiles(false, dark: false), contains('/maps/streets-v2/'));
    expect(
      MapConfig.tiles(false, dark: true),
      contains('/maps/streets-v2-dark/'),
    );
    expect(MapConfig.tiles(true, dark: true), contains('/maps/hybrid/'));
  });

  test('the app routes through the Odyssey proxy, with no key in the app', () {
    expect(
      MapConfig.routingProxyUrl,
      'https://utawljlztfnljigduycp.supabase.co/functions/v1/route',
    );
    expect(MapConfig.routingApiKey, isEmpty);
    expect(MapConfig.hasRoutingConfig, isTrue);
  });
  test(
    'proxy mode sends the signed-in token and profile, never a key',
    () async {
      late http.Request seen;
      final api = ApiRoutingProvider(
        enabled: true,
        proxyUrl: 'https://example.supabase.co/functions/v1/route',
        apiKey: '',
        token: () async => 'user-session-token',
        limiter: RoutingRateLimit(),
        client: MockClient((request) async {
          seen = request;
          return http.Response(
            jsonEncode({
              'features': [
                {
                  'geometry': {
                    'type': 'LineString',
                    'coordinates': [
                      [120.973, 14.59],
                      [120.98, 14.58],
                    ],
                  },
                  'properties': {
                    'summary': {'distance': 1200, 'duration': 900},
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final result = await api.route(
        const LatLng(14.59, 120.973),
        const LatLng(14.58, 120.98),
        TravelMode.walk,
      );
      expect(
        seen.url.toString(),
        'https://example.supabase.co/functions/v1/route',
      );
      expect(seen.headers['Authorization'], 'Bearer user-session-token');
      final body = jsonDecode(seen.body) as Map<String, Object?>;
      expect(body['profile'], 'foot-walking');
      expect(body['coordinates'], [
        [120.973, 14.59],
        [120.98, 14.58],
      ]);
      expect(result.isStraightLine, isFalse);
    },
  );
}
