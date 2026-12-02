import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/map_pin.dart';
import 'map_cloud.dart';

abstract interface class PinRepository {
  Future<List<MapPin>> load();
  Future<void> save(List<MapPin> pins);
}

class PreferencesPinRepository implements PinRepository {
  static const storageKey = 'odyssey.map.localPins.v1';

  @override
  Future<List<MapPin>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(storageKey);
    if (raw == null) return [];
    final rows = jsonDecode(raw) as List<Object?>;
    return rows
        .map((row) => MapPin.fromJson(row as Map<String, Object?>))
        .toList();
  }

  @override
  Future<void> save(List<MapPin> pins) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      storageKey,
      jsonEncode(
        pins.map((pin) => MapPin.fromJson(pin.toJson()).toJson()).toList(),
      ),
    );
    if (!saved) throw StateError('The device could not save your pins.');
  }
}

/// Saved pins on this device, kept in step with the signed-in account's
/// cloud ([MapCloud.current]) when there is one.
///
/// Saving writes the device copy first, so a pin is never lost offline; a
/// cloud write that fails is remembered and sent on the next load or save.
class SyncedPinRepository implements PinRepository {
  SyncedPinRepository({PinRepository? local, MapCloud? Function()? cloud})
    : local = local ?? PreferencesPinRepository(),
      _cloud = cloud ?? (() => MapCloud.current);

  static const pendingKey = 'odyssey.map.localPins.pending';

  final PinRepository local;
  final MapCloud? Function() _cloud;

  @override
  Future<List<MapPin>> load() async {
    final cloud = _cloud();
    final mine = await local.load();
    if (cloud == null) return mine;
    try {
      if (await _pending()) {
        await cloud.savePins(mine);
        await _setPending(false);
        return mine;
      }
      final saved = await cloud.loadPins();
      await local.save(saved);
      return saved;
    } on Object {
      return mine; // Offline: the device copy, synced next time.
    }
  }

  @override
  Future<void> save(List<MapPin> pins) async {
    await local.save(pins);
    final cloud = _cloud();
    if (cloud == null) return;
    try {
      await cloud.savePins(pins);
      await _setPending(false);
    } on Object {
      await _setPending(true);
    }
  }

  /// Sends pins saved while offline. Returns whether nothing is left.
  Future<bool> flush() async {
    final cloud = _cloud();
    if (cloud == null || !await _pending()) return true;
    try {
      await cloud.savePins(await local.load());
      await _setPending(false);
      return true;
    } on Object {
      return false;
    }
  }

  /// Removes this device's copy, e.g. when someone signs out.
  static Future<void> forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(PreferencesPinRepository.storageKey);
    await prefs.remove(pendingKey);
  }

  Future<bool> _pending() async =>
      (await SharedPreferences.getInstance()).getBool(pendingKey) ?? false;

  Future<void> _setPending(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value) {
      await prefs.setBool(pendingKey, true);
    } else {
      await prefs.remove(pendingKey);
    }
  }
}
