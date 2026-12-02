@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/services/local_walking_router.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/widgets/route_summary.dart';
import 'support/browser_assets.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';

void main() {
  testWidgets(
    'Chrome calculates the bundled pilot locally and shows directions',
    (tester) async {
      final bundle = BrowserAssets();
      final router = await tester.runAsync(
        () async =>
            LocalWalkingRouter(await OfflineAssets.open(bundle: bundle)),
      );
      final data = (await tester.runAsync(() => router!.graph()))!;
      final sample = (data['sample'] as List<Object?>).cast<List<Object?>>();
      RouteEndpoint point(int i) => RouteEndpoint(
        'Sample',
        LatLng(
          (sample[i][0] as num).toDouble(),
          (sample[i][1] as num).toDouble(),
        ),
      );
      final result = await tester.runAsync(
        () => router!.route(point(0), point(1)),
      );
      expect(
        result!.metres,
        closeTo((data['sampleNetworkMetres'] as num).toDouble(), .02),
      );
      await tester.runAsync(() async {
        await expectLater(
          router!.route(
            const RouteEndpoint('Outside', LatLng(16, 106)),
            point(1),
          ),
          throwsA(isA<RoutingFailure>()),
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OdysseyMapScreen(
              assetBundle: bundle,
              pinRepository: MemoryPins(),
            ),
          ),
        ),
      );
      await showMapActions(tester);
      await untilVisible(tester, find.text('Directions'));
      await tester.tap(find.text('Directions'));
      await advanceMap(tester);
      await tester.ensureVisible(find.text('Offline routing & coverage'));
      await tester.tap(find.text('Offline routing & coverage'));
      await advanceMap(tester);
      await tester.ensureVisible(find.text('Try sample walk'));
      await tester.tap(find.text('Try sample walk'));
      for (
        var i = 0;
        i < 120 && find.byType(RouteSummary).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(RouteSummary), findsOneWidget);
      await tester.ensureVisible(find.text('Drive'));
      await tester.tap(find.text('Drive'));
      await advanceMap(tester);
      expect(find.byType(RouteSummary), findsNothing);
      await tester.ensureVisible(find.text('Try sample drive'));
      await tester.tap(find.text('Try sample drive'));
      for (
        var i = 0;
        i < 120 && find.byType(RouteSummary).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(RouteSummary), findsOneWidget);
      expect(
        tester.widget<RouteSummary>(find.byType(RouteSummary)).route.mode,
        TravelMode.drive,
      );
      await tester.tap(find.byTooltip('Close directions'));
      await tester.pump();
      expect(find.byType(RouteSummary), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
