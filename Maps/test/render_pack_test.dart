import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/src/layers/offline_tile_layer.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_tile_provider.dart';
import 'support/workspace_assets.dart';

void main() {
  testWidgets('real bundled tiles paint a stable local viewport without HTTP', (
    tester,
  ) async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = NoNetwork();
    addTearDown(() => HttpOverrides.global = previous);
    final bundle = WorkspaceAssets();
    final source = await tester.runAsync(() async {
      final loader = FontLoader('packages/odyssey_map/OdysseyMapSans');
      loader.addFont(
        File(
          '${bundle.root}/assets/fonts/notosans.ttf',
        ).readAsBytes().then(ByteData.sublistView),
      );
      await loader.load();
      return OfflineTileProvider.open(await OfflineAssets.open(bundle: bundle));
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: ThemeData(fontFamily: 'packages/odyssey_map/OdysseyMapSans'),
          home: Scaffold(
            body: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(14.5995, 120.9842),
                initialZoom: 9,
                backgroundColor: Color(0xFFC7DFE3),
              ),
              children: [OfflineTileLayer(source: source!)],
            ),
          ),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    var land = 0;
    var water = 0;
    var roads = 0;
    var labels = 0;
    int? previousSignature;
    var stable = 0;
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        land = 0;
        water = 0;
        roads = 0;
        labels = 0;
        var signature = 0;
        for (var y = 100; y < 500; y++) {
          for (var x = 50; x < 750; x++) {
            final i = (y * image.width + x) * 4;
            bool near(int r, int g, int b) =>
                (rgba[i] - r).abs() < 5 &&
                (rgba[i + 1] - g).abs() < 5 &&
                (rgba[i + 2] - b).abs() < 5;
            if (near(242, 247, 236) || near(224, 234, 211)) land++;
            if (near(199, 223, 227)) water++;
            if (near(211, 183, 120)) roads++;
            // Anti-aliased glyph strokes blend with their pale halo/background.
            if (rgba[i] < 130 && rgba[i + 1] < 145 && rgba[i + 2] < 130) {
              labels++;
            }
            signature =
                (signature + rgba[i] + rgba[i + 1] * 3 + rgba[i + 2] * 7) %
                1000000007;
          }
        }
        stable = signature == previousSignature ? stable + 1 : 0;
        previousSignature = signature;
        final progress = vt.VectorTileLayer.debugTileProgress();
        if ((attempt >= 10 &&
                stable >= 2 &&
                !source.loading &&
                progress.ready == progress.total &&
                progress.queued == 0) ||
            attempt == 99) {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('${bundle.root}/.data').create(recursive: true);
          await File('${bundle.root}/.data/offline_preview.png').writeAsBytes(
            png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          );
        }
        image.dispose();
      });
      final progress = vt.VectorTileLayer.debugTileProgress();
      if (attempt >= 10 &&
          stable >= 2 &&
          !source.loading &&
          progress.ready == progress.total &&
          progress.queued == 0) {
        break;
      }
    }
    expect(land, greaterThan(1000));
    expect(water, greaterThan(1000));
    expect(roads, greaterThan(10));
    expect(
      labels,
      greaterThan(10),
      reason: 'Offline place labels must be painted',
    );
    expect(stable, greaterThanOrEqualTo(2));
    final progress = vt.VectorTileLayer.debugTileProgress();
    expect(progress.total, greaterThan(1));
    expect(
      progress.ready,
      progress.total,
      reason: 'The complete viewport must finish rendering',
    );
    expect(progress.queued, 0);
    expect(source.cachedChunkCount, lessThanOrEqualTo(8));
    await tester.pumpWidget(const SizedBox());
    source.dispose();
  });
}
