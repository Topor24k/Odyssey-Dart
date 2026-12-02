import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/services/local_walking_router.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_place_index.dart';
import 'package:odyssey_map/src/widgets/route_summary.dart';
import 'support/workspace_assets.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    HttpOverrides.global = NoNetwork();
  });
  tearDown(() {
    HttpOverrides.global = null;
  });
  test(
    'real walking sample follows only graph edges and matches independent builder distance',
    () async {
      final router = LocalWalkingRouter(
        await OfflineAssets.open(bundle: WorkspaceAssets()),
      );
      final graph = await router.graph();
      final sample = (graph['sample'] as List<Object?>).cast<List<Object?>>();
      RouteEndpoint endpoint(int i) => RouteEndpoint(
        'Sample',
        LatLng(
          (sample[i][0] as num).toDouble(),
          (sample[i][1] as num).toDouble(),
        ),
      );
      final route = await router.route(endpoint(0), endpoint(1));
      expect(
        route.metres,
        closeTo((graph['sampleNetworkMetres'] as num).toDouble(), .02),
      );
      expect(route.seconds, greaterThan(0));
      expect(route.points.length, greaterThan(3));
      final nodes = (graph['nodes'] as List<Object?>).cast<List<Object?>>();
      final indices = {
        for (var i = 0; i < nodes.length; i++)
          '${nodes[i][0]}/${nodes[i][1]}': i,
      };
      final edges = (graph['edges'] as List<Object?>)
          .cast<List<Object?>>()
          .map((e) => '${e[0]}/${e[1]}')
          .toSet();
      for (var i = 1; i < route.points.length; i++) {
        final a = route.points[i - 1], b = route.points[i];
        expect(
          edges,
          contains(
            '${indices['${a.latitude}/${a.longitude}']}/${indices['${b.latitude}/${b.longitude}']}',
          ),
        );
      }
      await expectLater(
        router.route(
          const RouteEndpoint('Outside', LatLng(16, 106)),
          endpoint(1),
        ),
        throwsA(isA<RoutingFailure>()),
      );
    },
  );
  test(
    'directed graph avoids unavailable reverse edges and rejects disconnected paths',
    () {
      final graph = <String, Object?>{
        'nodes': [
          [14.59, 120.975],
          [14.5901, 120.975],
          [14.5902, 120.975],
        ],
        'edges': [
          [0, 1, 10, 8, 'First'],
          [1, 2, 12, 10, 'Second'],
        ],
      };
      final route = findWalkingPath((
        graph,
        const LatLng(14.59, 120.975),
        const LatLng(14.5902, 120.975),
      ));
      expect(route.metres, 22);
      expect(route.segments.length, 2);
      expect(
        () => findWalkingPath((
          graph,
          const LatLng(14.5902, 120.975),
          const LatLng(14.59, 120.975),
        )),
        throwsA(isA<RoutingFailure>()),
      );
      expect(
        () => findWalkingPath((
          graph,
          const LatLng(14.58, 120.97),
          const LatLng(14.5902, 120.975),
        )),
        throwsA(isA<RoutingFailure>()),
      );
    },
  );
  test(
    'country and type search filters include the local travel atlas',
    () async {
      final index = OfflinePlaceIndex(
        await OfflineAssets.open(bundle: WorkspaceAssets()),
      );
      final hospitals = await index.search(
        'hospital',
        country: 'PH',
        category: 'Hospital',
      );
      expect(hospitals, isNotEmpty);
      expect(
        hospitals.every((p) => p.country == 'PH' && p.category == 'Hospital'),
        isTrue,
      );
      expect(
        await index.search('hospital', country: 'BN', category: 'Beach'),
        isEmpty,
      );
      index.release();
    },
  );
  testWidgets('Directions sample renders a local route summary and can close', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(
            assetBundle: WorkspaceAssets(),
            pinRepository: MemoryPins(),
          ),
        ),
      ),
    );
    await showMapActions(tester);
    await untilVisible(tester, find.text('Directions'));
    await tester.tap(find.text('Directions'));
    await advanceMap(tester);
    await untilVisible(tester, find.text('Offline routing & coverage'));
    await tester.ensureVisible(find.text('Offline routing & coverage'));
    await tester.tap(find.text('Offline routing & coverage'));
    await advanceMap(tester);
    await untilVisible(tester, find.text('Try sample walk'));
    await tester.ensureVisible(find.text('Try sample walk'));
    await tester.tap(find.text('Try sample walk'));
    await untilVisible(tester, find.byType(RouteSummary));
    expect(find.text('Sample start'), findsOneWidget);
    expect(find.text('Sample destination'), findsOneWidget);
    await tester.tap(find.byTooltip('Close directions'));
    await tester.pump();
    expect(find.byType(RouteSummary), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
