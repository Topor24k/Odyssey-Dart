@TestOn('browser')
library;

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:flutter_map_vector_tiles/src/mvt/mvt_decoder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/src/layers/offline_tile_layer.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_tile_provider.dart';
import 'support/browser_assets.dart';

const samples = <String, LatLng>{
  'Brunei': LatLng(4.9031, 114.9398),
  'Cambodia': LatLng(11.5564, 104.9282),
  'Indonesia': LatLng(-6.2088, 106.8456),
  'Laos': LatLng(17.9757, 102.6331),
  'Malaysia': LatLng(3.139, 101.6869),
  'Myanmar': LatLng(19.7633, 96.0785),
  'Philippines': LatLng(14.5995, 120.9842),
  'Singapore': LatLng(1.3521, 103.8198),
  'Thailand': LatLng(13.7563, 100.5018),
  'Timor-Leste': LatLng(-8.5569, 125.5603),
  'Vietnam': LatLng(21.0278, 105.8342),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'web provider returns directly decodable tiles for all 11 countries',
    () async {
      final source = await OfflineTileProvider.open(
        await OfflineAssets.open(bundle: BrowserAssets()),
      );
      addTearDown(source.dispose);
      for (final sample in samples.entries) {
        final point = sample.value;
        const z = 9;
        final x = ((point.longitude + 180) / 360 * (1 << z)).floor();
        final lat = point.latitude * math.pi / 180;
        final y =
            ((1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) /
                    2 *
                    (1 << z))
                .floor();
        final response = await source.load(vt.TileKey(z, x, y));
        expect(response, isA<vt.TileResponseData>(), reason: sample.key);
        // No manual gunzip here: these are exactly the bytes the browser draws.
        final bytes = (response as vt.TileResponseData).bytes;
        expect(bytes.take(2).toList(), isNot([0x1f, 0x8b]), reason: sample.key);
        final layers = decodeMvt(bytes).layers.map((layer) => layer.name);
        expect(layers, containsAll(['earth', 'roads']), reason: sample.key);
      }
      expect(source.error, isNull);
      expect(source.cachedChunkCount, lessThanOrEqualTo(8));
    },
  );

  testWidgets('Chrome draws land at overview and every country viewport', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final source = await tester.runAsync(
      () async => OfflineTileProvider.open(
        await OfflineAssets.open(bundle: BrowserAssets()),
      ),
    );
    final controller = MapController();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: FlutterMap(
              mapController: controller,
              options: const MapOptions(
                initialCenter: LatLng(9, 116.5),
                initialZoom: 4.5,
              ),
              children: [OfflineTileLayer(source: source!)],
            ),
          ),
        ),
      ),
    );
    final views = {'SEA overview': null, ...samples};
    for (final view in views.entries) {
      if (view.value != null) controller.move(view.value!, 8);
      var finished = false;
      for (var attempt = 0; attempt < 200; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        final progress = vt.VectorTileLayer.debugTileProgress();
        if (attempt >= 10 &&
            progress.total > 0 &&
            progress.ready == progress.total &&
            progress.queued == 0 &&
            !source.loading) {
          finished = true;
          break;
        }
      }
      expect(finished, isTrue, reason: '${view.key}: tiles must finish');
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      var land = 0;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        for (var i = 0; i < pixels.length; i += 4) {
          if ((pixels[i] - 242).abs() < 5 &&
              (pixels[i + 1] - 247).abs() < 5 &&
              (pixels[i + 2] - 236).abs() < 5) {
            land++;
          }
        }
        image.dispose();
      });
      expect(
        land,
        greaterThan(100),
        reason: '${view.key}: must show land, not blank blue',
      );
      expect(source.error, isNull, reason: view.key);
    }
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    source.dispose();
  });
}
