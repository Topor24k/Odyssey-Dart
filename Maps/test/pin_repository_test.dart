import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/services/offline_map_data.dart';
import 'package:odyssey_map/src/services/offline_assets.dart';
import 'package:odyssey_map/src/services/offline_place_index.dart';
import 'support/tiny_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const pin = MapPin(
    id: 'camp',
    name: 'Đà Nẵng camp',
    point: LatLng(16.05, 108.2),
    country: 'VN',
  );

  test('pins survive a new repository instance and can be removed', () async {
    await PreferencesPinRepository().save([pin]);
    final loaded = await PreferencesPinRepository().load();
    expect(loaded.single.name, pin.name);
    expect(loaded.single.point, pin.point);
    await PreferencesPinRepository().save([]);
    expect(await PreferencesPinRepository().load(), isEmpty);
  });

  test(
    'a failed write preserves old pins and does not block a subsequent write',
    () async {
      final repository = MemoryPins()..pins = [pin];
      final data = OfflineMapData(
        bundle: TinyAssets(),
        pinRepository: repository,
      );
      await data.load();
      repository.failWrite = true;
      await expectLater(data.deletePin(pin.id), throwsStateError);
      expect(data.pins.single.id, pin.id);
      repository.failWrite = false;
      await data.deletePin(pin.id);
      expect(data.pins, isEmpty);
      data.dispose();
    },
  );

  test('out-of-region pin data is rejected', () {
    expect(
      () => MapPin.fromJson({'id': 'bad', 'name': 'bad', 'lat': 80, 'lng': 0}),
      throwsFormatException,
    );
  });

  test('invalid names cannot overwrite saved pins', () async {
    final repository = PreferencesPinRepository();
    await repository.save([pin]);
    const invalid = MapPin(id: 'invalid', name: ' ', point: LatLng(16, 108));
    await expectLater(repository.save([invalid]), throwsFormatException);
    expect((await repository.load()).single.id, pin.id);
  });

  test(
    'superseded search requests are skipped and only the latest result is returned',
    () async {
      final assets = TinyAssets();
      final index = OfflinePlaceIndex(await OfflineAssets.open(bundle: assets));
      final superseded = index.search('Ma');
      final latest = index.search('Manila');
      expect(await superseded, isEmpty);
      expect((await latest).single.name, 'Manila');
      expect(assets.reads.where((name) => name.contains('search_')).length, 1);
      index.release();
    },
  );
}
