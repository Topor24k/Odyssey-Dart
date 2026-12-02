import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/travel_atlas.dart';
import 'support/tiny_assets.dart';
import 'support/workspace_assets.dart';
import 'support/widget_pumps.dart';

class AtlasFixture extends TinyAssets {
  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('tourist_spots.json')) {
      return ByteData.sublistView(
        Uint8List.fromList(
          utf8.encode(
            jsonEncode([
              {
                'id': '1',
                'name': 'Test museum',
                'lat': 9,
                'lng': 116.5,
                'kind': 'MUS',
                'country': 'PH',
                'category': 'Culture',
              },
            ]),
          ),
        ),
      );
    }
    return super.load(key);
  }
}

void main() {
  test(
    'real atlas covers all countries, obeys viewport/category and stays under budget',
    () async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = NoNetwork();
      addTearDown(() => HttpOverrides.global = previous);
      final bundle = WorkspaceAssets();
      final assets = await OfflineAssets.open(bundle: bundle);
      final atlas = TravelAtlas(assets);
      expect(bundle.reads.any((p) => p.contains('tourist_spots')), isFalse);
      await atlas.toggle();
      final all = atlas
          .visible(LatLngBounds(const LatLng(-11, 92), const LatLng(29, 141)))
          .toList();
      expect(all.length, 4363);
      expect(all.map((p) => p.place.country).toSet().length, 11);
      expect(all.map((p) => p.category).toSet().length, 6);
      final small = LatLngBounds(
        const LatLng(14.4, 120.8),
        const LatLng(14.9, 121.2),
      );
      atlas.filter('Health');
      final local = atlas.visible(small).toList();
      expect(local, isNotEmpty);
      expect(
        local.every(
          (p) => p.category == 'Health' && small.contains(p.place.point),
        ),
        isTrue,
      );
      final bytes = File(
        '${bundle.root}/assets/atlas/tourist_spots.json',
      ).lengthSync();
      expect(assets.manifest.dataBytes + bytes, lessThan(500000000));
      await atlas.toggle();
      expect(atlas.visible(small), isEmpty);
      atlas.dispose();
    },
  );

  testWidgets('map excludes landmark discovery while retaining Directions', (
    tester,
  ) async {
    final bundle = AtlasFixture();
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
    await untilVisible(tester, find.byType(FlutterMap));
    expect(find.text('Explore places'), findsNothing);
    expect(find.byTooltip('Test museum'), findsNothing);
    // The actions wait under the search until asked for.
    expect(find.text('Directions'), findsNothing);
    await showMapActions(tester);
    expect(find.text('Directions'), findsOneWidget);
    expect(bundle.reads.any((p) => p.contains('tourist_spots')), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
