import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/map_pin.dart';
import 'offline_assets.dart';
import 'offline_place_index.dart';
import 'offline_tile_provider.dart';
import 'pin_repository.dart';

class OfflineMapData extends ChangeNotifier {
  OfflineMapData({this.bundle, PinRepository? pinRepository})
    : pinRepository = pinRepository ?? PreferencesPinRepository();
  final AssetBundle? bundle;
  final PinRepository pinRepository;
  OfflineTileProvider? source;
  OfflinePlaceIndex? places;
  OfflineAssets? assets;
  List<MapPin> _pins = [];
  List<MapPin> get pins => List.unmodifiable(_pins);
  bool loading = false;
  bool pinsReady = false;
  String? problem;
  String? pinProblem;
  bool _disposed = false;
  Future<void> _writes = Future.value();

  Future<void> load() async {
    if (loading || _disposed) return;
    loading = true;
    problem = null;
    final previous = source;
    source = null;
    notifyListeners();
    previous?.dispose();
    try {
      final nextAssets = await OfflineAssets.open(bundle: bundle);
      final provider = await OfflineTileProvider.open(nextAssets);
      if (_disposed) {
        provider.dispose();
        return;
      }
      assets = nextAssets;
      source = provider;
      places?.dispose();
      places = OfflinePlaceIndex(nextAssets);
      try {
        _pins = await pinRepository.load();
        pinsReady = true;
        pinProblem = null;
      } on Object {
        pinProblem = 'Saved pins could not be read. Retry opening the map.';
        pinsReady = false;
      }
    } on Object {
      problem =
          'The local map pack could not be opened. Check the installation and retry.';
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> savePin(MapPin pin) => _change((pins) {
    pins.removeWhere((old) => old.id == pin.id);
    pins.add(pin);
  });

  Future<void> deletePin(String id) =>
      _change((pins) => pins.removeWhere((pin) => pin.id == id));

  Future<void> _change(void Function(List<MapPin>) change) {
    if (!pinsReady) {
      return Future.error(StateError('Pin storage is unavailable.'));
    }
    final operation = _writes.then((_) async {
      final next = [..._pins];
      change(next);
      await pinRepository.save(next);
      if (!_disposed) {
        _pins = next;
        notifyListeners();
      }
    });
    // A failed write must not prevent subsequent writes, or erase old pins.
    _writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  void releaseCaches() {
    source?.releaseChunks();
    places?.release();
  }

  @override
  void dispose() {
    _disposed = true;
    source?.dispose();
    places?.release();
    places?.dispose();
    super.dispose();
  }
}
