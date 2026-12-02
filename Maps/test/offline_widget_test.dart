import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';

void main() {
  testWidgets(
    'inactive tabs do not load the pack; camera survives switching tabs',
    (tester) async {
      final assets = TinyAssets();
      final pins = MemoryPins();
      final controller = MapController();
      Widget app(bool active) => MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(
            active: active,
            assetBundle: assets,
            pinRepository: pins,
            mapController: controller,
          ),
        ),
      );
      await tester.pumpWidget(app(false));
      expect(assets.reads, isEmpty);
      await tester.pumpWidget(app(true));
      await untilVisible(tester, find.byType(FlutterMap));
      controller.move(const LatLng(16, 108), 8);
      await tester.pump();
      final camera = controller.camera;
      await tester.pumpWidget(app(false));
      final count = assets.reads.length;
      await tester.pump(const Duration(seconds: 1));
      expect(assets.reads.length, count);
      await tester.pumpWidget(app(true));
      await tester.pump();
      expect(controller.camera.center, camera.center);
      expect(controller.camera.zoom, camera.zoom);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );

  testWidgets('offline search can save and remove a named pin', (tester) async {
    final assets = TinyAssets();
    final pins = MemoryPins();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(assetBundle: assets, pinRepository: pins),
        ),
      ),
    );
    await untilVisible(tester, find.byType(FlutterMap));
    expect(assets.reads.any((name) => name.contains('search_')), isFalse);
    await tester.enterText(find.byType(TextField), 'Manila');
    await tester.pump(const Duration(milliseconds: 300));
    final result = find.widgetWithText(ListTile, 'Manila');
    await untilVisible(tester, result);
    await tester.tap(result);
    await advanceMap(tester);
    // A result shows its place card first; saving is a choice there.
    expect(find.text('Save this place'), findsNothing);
    await untilVisible(tester, find.text('Save').hitTestable());
    await tester.tap(find.text('Save').hitTestable());
    await advanceMap(tester);
    await untilVisible(tester, find.text('Save this place'));
    await tester.enterText(find.byType(TextFormField), 'Manila camp');
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Save'),
      ),
    );
    await advanceMap(tester);
    expect(pins.pins.single.name, 'Manila camp');
    expect(pins.pins.single.point.latitude, closeTo(14.5995, 0.00001));
    await showMapActions(tester);
    await tester.tap(find.text('Tools'));
    await advanceMap(tester);
    await tester.tap(find.text('Saved places · 1'));
    await advanceMap(tester);
    expect(find.text('Manila camp'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Manila camp'));
    await advanceMap(tester);
    expect(pins.pins, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a tap opens no form: it closes what is open, then goes to the host', (
    tester,
  ) async {
    final pins = MemoryPins();
    LatLng? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(
            assetBundle: TinyAssets(),
            pinRepository: pins,
            onEmptyTap: (point) => tapped = point,
          ),
        ),
      ),
    );
    await untilVisible(tester, find.byType(FlutterMap));
    final spot =
        tester.getCenter(find.byType(FlutterMap)) + const Offset(40, 70);
    // With the actions open, a tap only closes them.
    await showMapActions(tester);
    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 400));
    await advanceMap(tester);
    expect(tapped, isNull);
    expect(find.text('Directions'), findsNothing);
    // On a clear map, the tap is the host's (Odyssey pins a story there).
    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tapped, isNotNull);
    expect(find.text('Save this place'), findsNothing);
    expect(pins.pins, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unavailable pack shows retry and can recover', (
    tester,
  ) async {
    final assets = TinyAssets()..failIndex = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(
            assetBundle: assets,
            pinRepository: MemoryPins(),
          ),
        ),
      ),
    );
    await untilVisible(tester, find.text('Retry'));
    expect(find.byType(FlutterMap), findsNothing);
    assets.failIndex = false;
    await tester.tap(find.text('Retry'));
    await untilVisible(tester, find.byType(FlutterMap));
    await tester.pumpWidget(const SizedBox());
  });
}
