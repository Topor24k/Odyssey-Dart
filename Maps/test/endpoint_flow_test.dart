import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/widgets/route_summary.dart';
import 'package:odyssey_map/src/widgets/search_filters.dart';
import 'support/workspace_assets.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';

void main() {
  testWidgets('From saved pin and To map selection calculate, swap and close', (
    tester,
  ) async {
    final old = HttpOverrides.current;
    HttpOverrides.global = NoNetwork();
    addTearDown(() => HttpOverrides.global = old);
    final bundle = WorkspaceAssets();
    final raw =
        jsonDecode(
              File(
                '${bundle.root}/assets/atlas/pilot_walk.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final points = (raw['sample'] as List<Object?>).cast<List<Object?>>();
    LatLng point(int i) => LatLng(
      (points[i][0] as num).toDouble(),
      (points[i][1] as num).toDouble(),
    );
    final pins = MemoryPins()
      ..pins = [
        MapPin(
          id: 'start',
          name: 'Saved starting point',
          point: point(0),
          country: 'PH',
        ),
      ];
    final map = MapController();
    final states = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(
            assetBundle: bundle,
            pinRepository: pins,
            mapController: map,
            onDirectionsChanged: states.add,
          ),
        ),
      ),
    );
    await showMapActions(tester);
    await untilVisible(tester, find.text('Directions'));
    await tester.tap(find.text('Directions'));
    await advanceMap(tester);
    expect(states, [true]);
    await tester.ensureVisible(find.text('From'));
    await tester.tap(find.text('From'));
    await advanceMap(tester);
    await tester.tap(
      find.byTooltip('Filter search by country or type').hitTestable(),
    );
    await advanceMap(tester);
    final philippines = find.byWidgetPredicate(
      (widget) =>
          widget is CheckedPopupMenuItem<String> &&
          widget.value == 'country:PH',
    );
    await tester.ensureVisible(philippines);
    await tester.tap(philippines.hitTestable());
    await advanceMap(tester);
    expect(
      tester.widget<SearchFilters>(find.byType(SearchFilters).last).country,
      'PH',
    );
    await tester.ensureVisible(find.text('Saved starting point'));
    await tester.tap(find.text('Saved starting point').hitTestable());
    await advanceMap(tester);
    await tester.ensureVisible(find.text('To'));
    await tester.tap(find.text('To'));
    await advanceMap(tester);
    await tester.tap(find.text('Pick on the map instead'));
    await advanceMap(tester);
    map.move(point(1), 16);
    await advanceMap(tester);
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await advanceMap(tester);
    expect(find.text('Map selection'), findsOneWidget);
    await tester.ensureVisible(find.text('Calculate walking route'));
    await tester.tap(find.text('Calculate walking route'));
    await untilVisible(tester, find.byType(RouteSummary));
    final result = tester.widget<RouteSummary>(find.byType(RouteSummary)).route;
    expect(result.metres, inInclusiveRange(500, 850));
    expect(
      pins.pins.length,
      1,
      reason: 'Picking a route endpoint must not save a new pin',
    );
    await tester.ensureVisible(find.byTooltip('Swap From and To'));
    await tester.tap(find.byTooltip('Swap From and To'));
    await tester.pump();
    expect(find.byType(RouteSummary), findsNothing);
    await tester.tap(find.byTooltip('Close directions'));
    await tester.pump();
    expect(states, [true, false]);
    await tester.pumpWidget(const SizedBox());
    map.dispose();
  });
}
