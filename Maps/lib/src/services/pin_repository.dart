import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/map_pin.dart';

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
