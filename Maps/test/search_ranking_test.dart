import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/services/hybrid_geocoder.dart';

// Shaped like the services' real answers for "Bago Gallera".
final _maptiler = jsonEncode({
  'features': [
    {
      'id': 'place.1',
      'text': 'Bago Gallera',
      'place_name': 'Bago Gallera, Davao City, Philippines',
      'place_type': ['place'],
      'center': [125.53, 7.08],
      'properties': {'country_code': 'ph'},
    },
    {
      'id': 'address.2',
      'text': 'Mintal-Bago Gallera Road',
      'place_name': 'Mintal-Bago Gallera Road, 8000 Davao City, Philippines',
      'place_type': ['address'],
      'center': [125.50, 7.09],
      'properties': {'country_code': 'ph'},
    },
    {
      'id': 'municipality.3',
      'text': 'Bago',
      'place_name': 'Bago, Philippines',
      'place_type': ['municipality'],
      'center': [122.84, 10.54],
      'properties': {'country_code': 'ph'},
    },
    {
      'id': 'place.4',
      'text': 'Somewhere',
      'place_name': 'Somewhere, Japan',
      'place_type': ['place'],
      'center': [139.7, 35.6],
      'properties': {'country_code': 'jp'},
    },
  ],
});

final _photon = jsonEncode({
  'features': [
    {
      'geometry': {
        'coordinates': [125.5302, 7.0801],
      },
      'properties': {
        'osm_type': 'R',
        'osm_id': 11,
        'osm_key': 'place',
        'osm_value': 'suburb',
        'name': 'Bago Gallera',
        'city': 'Davao City',
        'state': 'Davao Region',
        'countrycode': 'PH',
      },
    },
    {
      'geometry': {
        'coordinates': [125.531, 7.081],
      },
      'properties': {
        'osm_type': 'N',
        'osm_id': 12,
        'osm_key': 'amenity',
        'osm_value': 'school',
        'name': 'Bago Gallera Elementary School',
        'city': 'Davao City',
        'state': 'Davao Region',
        'countrycode': 'PH',
      },
    },
    {
      'geometry': {
        'coordinates': [125.52, 7.07],
      },
      'properties': {
        'osm_type': 'W',
        'osm_id': 13,
        'osm_key': 'waterway',
        'osm_value': 'stream',
        'name': 'Bago Gallera Creek',
        'city': 'Davao City',
        'state': 'Davao Region',
        'countrycode': 'PH',
      },
    },
  ],
});

OfflinePlace _place(
  String name,
  LatLng point, {
  String kind = 'PPL',
  int population = 0,
  String? detail,
}) => OfflinePlace(
  id: 'test:$name:${point.latitude}',
  name: name,
  point: point,
  country: 'PH',
  kind: kind,
  population: population,
  detail: detail,
);

void main() {
  const davao = LatLng(7.07, 125.61);

  test('MapTiler answers keep a clean location line and what they are', () {
    final places = parseMaptiler(_maptiler);
    expect(places.map((p) => p.name), [
      'Bago Gallera',
      'Mintal-Bago Gallera Road',
      'Bago',
    ]); // Japan is outside Southeast Asia, so it's dropped.
    expect(places[0].subtitle, 'Settlement · Davao City, Philippines');
    expect(places[1].category, 'Street');
    expect(places[1].detail, 'Davao City, Philippines'); // no postcode
  });

  test('Photon answers name the town and province', () {
    final places = parsePhoton(_photon);
    expect(
      places[0].subtitle,
      'Settlement · Davao City, Davao Region, Philippines',
    );
    expect(places[1].category, 'Landmark');
    expect(places[2].category, 'Water');
  });

  test('the exact name comes first, then names that start with it', () {
    final ranked = rankPlaces('bago gallera', [
      _place('Bago Gallera Elementary School', davao, kind: 'POI'),
      _place('Bago', const LatLng(10.54, 122.84), population: 70000),
      _place('Bago Gallera', davao),
    ]);
    expect(ranked.map((p) => p.name), [
      'Bago Gallera',
      'Bago Gallera Elementary School',
      'Bago',
    ]);
  });

  test('among equally good names, the one near the map comes first', () {
    final ranked = rankPlaces('san jose', [
      _place('San Jose', const LatLng(15.79, 120.99)), // Nueva Ecija
      _place('San Jose', const LatLng(7.03, 125.55)), // near Davao
    ], near: davao);
    expect(ranked.first.point.latitude, closeTo(7.03, 0.001));
  });

  test('streets come last, unless a street was asked for', () {
    final places = [
      _place('Rizal Street', davao, kind: 'ROAD'),
      _place('Rizal', const LatLng(14.6, 121.3), population: 300000),
    ];
    expect(rankPlaces('rizal', places).first.name, 'Rizal');
    expect(rankPlaces('rizal street', places).first.name, 'Rizal Street');
  });

  test('the same place from two services shows once, with its location', () {
    final ranked = rankPlaces('bago gallera', [
      _place('Bago Gallera', davao),
      _place(
        'Bago Gallera',
        const LatLng(7.0705, 125.6105),
        detail: 'Davao City',
      ),
    ]);
    expect(ranked, hasLength(1));
    expect(ranked.single.detail, 'Davao City');
  });

  test('search asks MapTiler and Photon together and ranks it all', () async {
    MapConfig.networkOverride = true;
    addTearDown(() => MapConfig.networkOverride = false);
    final asked = <String>[];
    final geocoder = HybridGeocoder(
      client: MockClient((request) async {
        asked.add(request.url.host);
        final body = request.url.host.contains('maptiler')
            ? _maptiler
            : _photon;
        return http.Response.bytes(utf8.encode(body), 200);
      }),
    );
    final results = await geocoder.search('Bago Gallera', [
      _place('Bago', const LatLng(10.54, 122.84), population: 70000),
    ], near: davao);
    expect(asked.toSet(), {'api.maptiler.com', 'photon.komoot.io'});
    expect(results.first.name, 'Bago Gallera');
    expect(results.where((p) => p.name == 'Bago Gallera'), hasLength(1));
    expect(results.last.name, 'Bago');
    expect(
      results.map((p) => p.name),
      contains('Bago Gallera Elementary School'),
    );
  });

  test('offline, the place list still answers, ranked the same way', () async {
    final geocoder = HybridGeocoder(
      client: MockClient((_) async => throw StateError('no network')),
    );
    final results = await geocoder.search('cebu', [
      _place('Cebu City', const LatLng(10.3, 123.9), population: 900000),
      _place('Cebu', const LatLng(10.3, 123.9), kind: 'ISL'),
    ]);
    expect(results.map((p) => p.name), ['Cebu', 'Cebu City']);
  });
}
