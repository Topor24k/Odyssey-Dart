import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/src/models/driving_graph.dart';
import 'package:odyssey_map/src/models/walking_route.dart';
import 'package:odyssey_map/src/services/driving_path.dart';
import 'package:odyssey_map/src/services/local_driving_router.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'support/workspace_assets.dart';

const a = LatLng(14.59, 120.975), b = LatLng(14.5902, 120.975);
Map<String, Object?> fixture(
  List<List<Object?>> edges, [
  List<List<int>> bans = const [],
]) => {
  'schema': 1,
  'profile': 'car',
  'bounds': [14.579, 120.967, 14.598, 120.985],
  'nodes': [
    [14.59, 120.975],
    [14.5901, 120.975],
    [14.5902, 120.975],
    [14.5901, 120.9751],
  ],
  'sample': [
    [14.59, 120.975],
    [14.5902, 120.975],
  ],
  'edges': edges,
  'forbiddenTurns': bans,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => HttpOverrides.global = NoNetwork());
  tearDown(() => HttpOverrides.global = null);
  test(
    'real driving sample matches independent Python edge-state search',
    () async {
      final assets = WorkspaceAssets();
      final router = LocalDrivingRouter(
        await OfflineAssets.open(bundle: assets),
      );
      final graph = await router.graph();
      final result = await router.route(
        RouteEndpoint('A', graph.sample[0]),
        RouteEndpoint('B', graph.sample[1]),
      );
      final raw =
          jsonDecode(
                File(
                  '${assets.root}/assets/atlas/pilot_drive.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>;
      expect(result.mode, TravelMode.drive);
      expect(
        result.metres,
        closeTo((raw['sampleNetworkMetres'] as num).toDouble(), .02),
      );
      expect(
        result.seconds,
        closeTo((raw['sampleSeconds'] as num).toDouble(), .002),
      );
      final pairs = {
        for (final e in graph.edges) (graph.nodes[e.from], graph.nodes[e.to]),
      };
      for (var i = 1; i < result.points.length; i++) {
        expect(pairs, contains((result.points[i - 1], result.points[i])));
      }
      await expectLater(
        router.route(
          const RouteEndpoint('Outside', LatLng(16, 106)),
          RouteEndpoint('B', graph.sample[1]),
        ),
        throwsA(isA<RoutingFailure>()),
      );
    },
  );
  test(
    'forbidden turn can be avoided by a different arrival at the same node',
    () {
      final graph = DrivingGraph.fromJson(
        fixture(
          [
            [0, 1, 10, 1, 'Blocked approach'],
            [1, 2, 10, 1, 'Exit'],
            [0, 3, 20, 3, 'Detour'],
            [3, 1, 20, 3, 'Legal approach'],
          ],
          [
            [0, 1],
          ],
        ),
      );
      final route = findDrivingPath((graph, a, b));
      expect(route.seconds, 7);
      expect(route.points, [a, graph.nodes[3], graph.nodes[1], b]);
    },
  );
  test(
    'driving minimizes time rather than walking distance and obeys one-way edges',
    () {
      final graph = DrivingGraph.fromJson(
        fixture([
          [0, 1, 10, 10, 'Short slow'],
          [1, 2, 10, 10, 'Short slow'],
          [0, 3, 200, 2, 'Long fast'],
          [3, 2, 200, 2, 'Long fast'],
        ]),
      );
      final route = findDrivingPath((graph, a, b));
      expect(route.seconds, 4);
      expect(route.metres, 400);
      expect(
        () => findDrivingPath((graph, b, a)),
        throwsA(isA<RoutingFailure>()),
      );
      expect(
        () => findDrivingPath((graph, const LatLng(14.58, 120.97), b)),
        throwsA(isA<RoutingFailure>()),
      );
    },
  );
  test(
    'blocked-only route and corrupted driving data never become straight lines',
    () {
      final raw = fixture(
        [
          [0, 1, 10, 1, 'A'],
          [1, 2, 10, 1, 'B'],
        ],
        [
          [0, 1],
        ],
      );
      expect(
        () => findDrivingPath((DrivingGraph.fromJson(raw), a, b)),
        throwsA(isA<RoutingFailure>()),
      );
      expect(
        () => DrivingGraph.fromJson({...raw, 'schema': 99}),
        throwsFormatException,
      );
      expect(
        () => DrivingGraph.fromJson({
          ...raw,
          'forbiddenTurns': [
            [99, 0],
          ],
        }),
        throwsFormatException,
      );
    },
  );
}
