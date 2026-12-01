import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/src/layers/offline_tile_layer.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_tile_provider.dart';
import 'package:odyssey_map/src/widgets/offline_feedback.dart';
import 'support/corrupt_tile_assets.dart';
import 'support/tiny_assets.dart';

void main() {
  testWidgets('renderer decode failure reaches the map Retry UI', (
    tester,
  ) async {
    final source = await OfflineTileProvider.open(
      await OfflineAssets.open(
        bundle: CorruptTileAssets(TinyAssets(), gzip: false),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              FlutterMap(
                options: const MapOptions(
                  initialCenter: LatLng(14.5995, 120.9842),
                  initialZoom: 9,
                ),
                children: [OfflineTileLayer(source: source)],
              ),
              OfflineFeedback(source: source, onRetry: () {}),
            ],
          ),
        ),
      ),
    );
    for (var attempt = 0; attempt < 120 && source.error == null; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(source.error, 'A local map tile could not be decoded.');
    expect(find.text(source.error!), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Local pack · 11 countries'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    source.dispose();
  });
}
