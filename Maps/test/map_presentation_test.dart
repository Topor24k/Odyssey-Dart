import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/widgets/route_summary.dart';
import 'support/workspace_assets.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';

void main() {
  testWidgets(
    'real map keeps desktop discovery, place details and route planning usable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.binding.setSurfaceSize(null);
      });
      final bundle = WorkspaceAssets();
      await tester.runAsync(() async {
        for (final font in [
          ('packages/odyssey_map/OdysseyMapSans', 'assets/fonts/notosans.ttf'),
          (
            'MaterialIcons',
            'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
          ),
        ]) {
          final loader = FontLoader(font.$1)
            ..addFont(
              File(
                '${bundle.root}/${font.$2}',
              ).readAsBytes().then(ByteData.sublistView),
            );
          await loader.load();
        }
      });
      final map = MapController();
      final key = GlobalKey();
      Future<void> screenshot(String name) async {
        await advanceMap(tester);
        for (var i = 0; i < 25; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await Directory('${bundle.root}/.data').create(recursive: true);
          await File('${bundle.root}/.data/$name.png').writeAsBytes(
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          );
          image.dispose();
        });
      }

      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: ThemeData(
              fontFamily: 'packages/odyssey_map/OdysseyMapSans',
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xffc4ef39),
              ),
            ),
            home: Scaffold(
              body: OdysseyMapScreen(
                assetBundle: bundle,
                pinRepository: MemoryPins(),
                mapController: map,
              ),
            ),
          ),
        ),
      );
      await untilVisible(tester, find.byType(FlutterMap));
      map.move(const LatLng(14.59, 120.975), 13);
      expect(find.text('Explore places'), findsNothing);
      await screenshot('hybrid_map_preview');
      await showMapActions(tester);
      await tester.tap(find.text('Directions'));
      await advanceMap(tester);
      await tester.ensureVisible(find.text('Offline routing & coverage'));
      await tester.tap(find.text('Offline routing & coverage'));
      await advanceMap(tester);
      await tester.ensureVisible(find.text('Try sample walk'));
      await tester.tap(find.text('Try sample walk'));
      await untilVisible(tester, find.byType(RouteSummary));
      await tester.ensureVisible(find.byType(RouteSummary));
      await screenshot('directions_preview');
      await tester.ensureVisible(find.text('Drive'));
      await tester.tap(find.text('Drive'));
      await advanceMap(tester);
      await tester.ensureVisible(find.text('Try sample drive'));
      await tester.tap(find.text('Try sample drive'));
      await untilVisible(tester, find.byType(RouteSummary));
      await tester.ensureVisible(find.byType(RouteSummary));
      await screenshot('driving_preview');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      map.dispose();
    },
  );
}
