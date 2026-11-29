import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A place in the Philippine Standard Geographic Code: a region, province
/// or city/municipality.
@immutable
class PhPlace {
  const PhPlace(this.code, this.name);

  final String code;
  final String name;
}

/// The PSA's list of regions, provinces, cities and municipalities, and
/// barangays (assets/data/ph_places.json, built by
/// tool/data/build_ph_places.py). Loaded once, off the main thread.
class PhPlaces {
  PhPlaces._(this._data);

  final Map<String, dynamic> _data;

  static Future<PhPlaces>? _loading;

  static Future<PhPlaces> load() => _loading ??= _read();

  static Future<PhPlaces> _read() async {
    final text = await rootBundle.loadString('assets/data/ph_places.json');
    final data = await compute(_decode, text);
    return PhPlaces._(data);
  }

  static Map<String, dynamic> _decode(String text) =>
      jsonDecode(text) as Map<String, dynamic>;

  List<PhPlace> get regions => [
    for (final r in _data['regions'] as List)
      PhPlace(r[0] as String, r[1] as String),
  ];

  List<PhPlace> provincesIn(String regionCode) => [
    for (final p in _data['provinces'] as List)
      if (p[2] == regionCode) PhPlace(p[0] as String, p[1] as String),
  ];

  /// Cities and municipalities of a province — or, with no province, those
  /// that belong to the region directly (Metro Manila's, for instance).
  List<PhPlace> citiesIn({required String regionCode, String? provinceCode}) =>
      [
        for (final c in _data['cities'] as List)
          if (c[3] == regionCode && c[2] == (provinceCode ?? ''))
            PhPlace(c[0] as String, c[1] as String),
      ];

  bool regionHasDirectCities(String regionCode) =>
      citiesIn(regionCode: regionCode).isNotEmpty;

  List<String> barangaysIn(String cityCode) => [
    for (final b in (_data['barangays'] as Map)[cityCode] as List? ?? const [])
      b as String,
  ];
}
