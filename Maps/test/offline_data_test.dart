import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
// Validate the binary data against the decoder in our licensed local renderer.
import 'package:flutter_map_vector_tiles/src/mvt/mvt_decoder.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_place_index.dart';
import 'package:odyssey_map/src/services/offline_tile_provider.dart';
import 'package:odyssey_map/src/services/search_normalization.dart';
import 'support/workspace_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? previous;
  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = NoNetwork();
  });
  tearDown(() => HttpOverrides.global = previous);

  test(
    'pack covers 11 countries, is below 500 MB, and loads only metadata first',
    () async {
      final bundle = WorkspaceAssets();
      final assets = await OfflineAssets.open(bundle: bundle);
      expect(assets.manifest.countries.length, 11);
      expect(
        assets.manifest.countries.values.every((count) => count > 0),
        isTrue,
      );
      expect(assets.manifest.placeCount, greaterThan(600000));
      final files = Directory(
        '${bundle.root}/assets/offline',
      ).listSync().whereType<File>();
      final bytes = files.fold<int>(0, (sum, file) => sum + file.lengthSync());
      final fonts = Directory(
        '${bundle.root}/assets/fonts',
      ).listSync().whereType<File>();
      final total =
          bytes + fonts.fold<int>(0, (sum, file) => sum + file.lengthSync());
      expect(total, lessThan(500000000));
      expect(assets.manifest.dataBytes, total);
      final source = await OfflineTileProvider.open(assets);
      expect(bundle.reads.any((name) => name.endsWith('.bin')), isFalse);
      expect(bundle.reads.any((name) => name.contains('search_')), isFalse);
      source.dispose();
    },
  );

  test(
    'cities in every SEA country are searchable with HTTP disabled',
    () async {
      final assets = await OfflineAssets.open(bundle: WorkspaceAssets());
      final index = OfflinePlaceIndex(assets);
      const queries = {
        'BN': 'Bandar Seri Begawan',
        'KH': 'Phnom Penh',
        'ID': 'Jakarta',
        'LA': 'Vientiane',
        'MY': 'Kuala Lumpur',
        'MM': 'Yangon',
        'PH': 'Manila',
        'SG': 'Singapore',
        'TH': 'Bangkok',
        'TL': 'Dili',
        'VN': 'Hanoi',
      };
      for (final entry in queries.entries) {
        final results = await index.search(entry.value);
        expect(
          results.any((place) => place.country == entry.key),
          isTrue,
          reason: '${entry.value} must be searchable in ${entry.key}',
        );
      }
      expect(normalizePlaceName('Đà Nẵng'), 'da nang');
      expect(
        (await index.search('Đà Nẵng')).any((p) => p.country == 'VN'),
        isTrue,
      );
      expect(await index.search('zzzznonexistentplace'), isEmpty);
      expect(await index.search('a'), isEmpty);
      index.release();
    },
  );

  test(
    'a real Manila tile decodes and cancellation does not read extra chunks',
    () async {
      final bundle = WorkspaceAssets();
      final source = await OfflineTileProvider.open(
        await OfflineAssets.open(bundle: bundle),
      );
      const z = 11;
      final x = ((120.9842 + 180) / 360 * (1 << z)).floor();
      final lat = 14.5995 * math.pi / 180;
      final y =
          ((1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) /
                  2 *
                  (1 << z))
              .floor();
      final response = await source.load(vt.TileKey(z, x, y));
      expect(response, isA<vt.TileResponseData>());
      final bytes = (response as vt.TileResponseData).bytes;
      final tile = decodeMvt(
        Uint8List.fromList(GZipDecoder().decodeBytes(bytes)),
      );
      expect(tile.layers.any((layer) => layer.name == 'roads'), isTrue);
      final before = bundle.reads.length;
      final token = vt.CancellationToken()..cancel();
      expect(
        await source.load(vt.TileKey(z, x, y), cancellation: token),
        isA<vt.TileResponseCancelled>(),
      );
      expect(bundle.reads.length, before);
      source.releaseChunks();
      expect(source.cachedChunkCount, 0);
      expect(
        await source.load(vt.TileKey(z, x, y)),
        isA<vt.TileResponseCancelled>(),
      );
      source.dispose();
    },
  );

  test('tile chunk cache never retains more than eight chunks', () async {
    final assets = await OfflineAssets.open(bundle: WorkspaceAssets());
    final raw = await assets.json('tile_index.json') as Map<String, Object?>;
    final source = await OfflineTileProvider.open(assets);
    final seen = <int>{};
    for (final entry in raw.entries) {
      final chunk = ((entry.value as List<Object?>)[0] as num).toInt();
      if (!seen.add(chunk)) continue;
      final parts = entry.key.split('/').map(int.parse).toList();
      await source.load(vt.TileKey(parts[0], parts[1], parts[2]));
      expect(source.cachedChunkCount, lessThanOrEqualTo(8));
      if (seen.length == 12) break;
    }
    expect(seen.length, 12);
    source.dispose();
  });
}
