import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'detail_map_layers.dart';

List<String> offlineFontFamilies(bool packaged) => [
  for (final name in ['Sans', 'Thai', 'Lao', 'Khmer', 'Myanmar'])
    '${packaged ? 'packages/odyssey_map/' : ''}OdysseyMap$name',
];

vt.Theme offlineVectorTheme({required bool dark, required bool packaged}) {
  final land = dark ? '#151712' : '#f2f7ec';
  final water = dark ? '#0b181e' : '#c7dfe3';
  final ink = dark ? '#f2f7ec' : '#0e0f0c';
  Map<String, Object?> fill(String id, String layer, String color) => {
    'id': id,
    'type': 'fill',
    'source': 'local',
    'source-layer': layer,
    'paint': {'fill-color': color},
  };
  return const vt.ThemeReader(logger: vt.Logger.console()).read({
    'version': 8,
    'name': 'Odyssey offline ${dark ? 'dark' : 'light'}',
    'sources': <String, Object?>{},
    'layers': <Map<String, Object?>>[
      {
        'id': 'ocean',
        'type': 'background',
        'paint': {'background-color': water},
      },
      fill('land', 'earth', land),
      fill('parks', 'landcover', dark ? '#1e281c' : '#e6f2d8'),
      ...detailAreaLayers(dark),
      fill('water', 'water', water),
      {
        'id': 'rivers',
        'type': 'line',
        'source': 'local',
        'source-layer': 'water',
        'filter': ['==', r'$type', 'LineString'],
        'paint': {'line-color': water, 'line-width': 1.1},
      },
      {
        'id': 'borders',
        'type': 'line',
        'source': 'local',
        'source-layer': 'boundaries',
        'paint': {
          'line-color': dark ? '#4e5647' : '#89977d',
          'line-width': 0.9,
          'line-dasharray': [3, 2],
        },
      },
      {
        'id': 'major-roads',
        'type': 'line',
        'source': 'local',
        'source-layer': 'roads',
        'filter': ['in', 'kind', 'highway', 'major_road'],
        'paint': {
          'line-color': dark ? '#8ea652' : '#d3b778',
          'line-width': [
            'interpolate',
            ['linear'],
            ['zoom'],
            4,
            0.4,
            12,
            1.8,
            16,
            3,
          ],
        },
      },
      ...detailTransportLayers(dark, offlineFontFamilies(packaged)),
      {
        'id': 'places',
        'type': 'symbol',
        'source': 'local',
        'source-layer': 'places',
        'layout': {
          'text-field': [
            'coalesce',
            ['get', 'name:en'],
            ['get', 'name'],
          ],
          'text-font': offlineFontFamilies(packaged),
          'text-size': [
            'match',
            ['get', 'kind'],
            'country',
            18,
            'region',
            14,
            12,
          ],
          'text-max-width': 10,
          'text-padding': 8,
        },
        'paint': {
          'text-color': ink,
          'text-halo-color': land,
          'text-halo-width': 1.5,
        },
      },
    ],
  });
}
