@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:flutter_test/flutter_test.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_tile_provider.dart';
import 'package:odyssey_map/src/widgets/offline_feedback.dart';
import 'support/corrupt_tile_assets.dart';
import 'support/browser_assets.dart';

void main() {
  testWidgets('damaged browser gzip tile exposes an error and Retry', (
    tester,
  ) async {
    final source = await tester.runAsync(
      () async => OfflineTileProvider.open(
        await OfflineAssets.open(bundle: CorruptTileAssets(BrowserAssets())),
      ),
    );
    final response = await tester.runAsync(
      () => source!.load(const vt.TileKey(9, 428, 235)),
    );
    expect(response, isA<vt.TileResponseError>());
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OfflineFeedback(source: source!, onRetry: () => retried = true),
        ),
      ),
    );
    expect(
      find.textContaining('could not be read or decompressed'),
      findsOneWidget,
    );
    expect(find.text('Local pack · 11 countries'), findsNothing);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
    await tester.pumpWidget(const SizedBox());
    source.dispose();
  });
}
