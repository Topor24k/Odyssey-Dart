import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/widgets/route_summary.dart';
import 'support/workspace_assets.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';

void main() {
  testWidgets('Drive sample calculates locally and switching modes clears it', (
    tester,
  ) async {
    HttpOverrides.global = NoNetwork();
    addTearDown(() => HttpOverrides.global = null);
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
    await tester.ensureVisible(find.text('Drive'));
    await tester.tap(find.text('Drive'));
    await advanceMap(tester);
    expect(find.text('Try sample drive'), findsNothing);
    expect(find.textContaining('Offline mode:'), findsOneWidget);
    await tester.ensureVisible(find.text('Offline routing & coverage'));
    await tester.tap(find.text('Offline routing & coverage'));
    await advanceMap(tester);
    expect(find.text('Regional basemap'), findsOneWidget);
    expect(find.text('Regional place search'), findsOneWidget);
    expect(find.text('Online road routing'), findsOneWidget);
    expect(find.text('Offline routing graph'), findsOneWidget);
    await tester.ensureVisible(find.text('Try sample drive'));
    await tester.tap(find.text('Try sample drive'));
    await untilVisible(tester, find.byType(RouteSummary));
    expect(
      tester.widget<RouteSummary>(find.byType(RouteSummary)).route.mode,
      TravelMode.drive,
    );
    await tester.ensureVisible(find.text('Motorcycle approx.'));
    await tester.tap(find.text('Motorcycle approx.'));
    await advanceMap(tester);
    expect(
      find.textContaining('motorcycle restrictions may differ'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Walk'));
    await tester.tap(find.text('Walk'));
    await tester.pump();
    expect(find.byType(RouteSummary), findsNothing);
    expect(find.textContaining('Walk ·'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
