List<Map<String, Object?>> detailAreaLayers(bool dark) => [
  {
    'id': 'green-spaces',
    'type': 'fill',
    'source': 'local',
    'source-layer': 'landuse',
    'minzoom': 7,
    'filter': [
      'in',
      'kind',
      'forest',
      'wood',
      'park',
      'national_park',
      'nature_reserve',
      'protected_area',
    ],
    'paint': {'fill-color': dark ? '#2d4028' : '#d9e7cb'},
  },
  {
    'id': 'beaches',
    'type': 'fill',
    'source': 'local',
    'source-layer': 'landuse',
    'minzoom': 9,
    'filter': ['in', 'kind', 'beach', 'sand'],
    'paint': {'fill-color': dark ? '#5b5235' : '#efe2b7'},
  },
];

List<Map<String, Object?>> detailTransportLayers(
  bool dark,
  List<String> fonts,
) => [
  {
    'id': 'local-roads',
    'type': 'line',
    'source': 'local',
    'source-layer': 'roads',
    'minzoom': 10,
    'filter': ['in', 'kind', 'minor_road', 'path'],
    'paint': {'line-color': dark ? '#879478' : '#c6c2a5', 'line-width': 0.8},
  },
  {
    'id': 'railways',
    'type': 'line',
    'source': 'local',
    'source-layer': 'roads',
    'minzoom': 8,
    'filter': ['==', 'kind', 'rail'],
    'paint': {
      'line-color': dark ? '#b3a6a0' : '#8f8781',
      'line-width': 1.2,
      'line-dasharray': [3, 2],
    },
  },
  {
    'id': 'ferry-links',
    'type': 'line',
    'source': 'local',
    'source-layer': 'roads',
    'minzoom': 7,
    'filter': ['==', 'kind', 'ferry'],
    'paint': {
      'line-color': dark ? '#7fb4c8' : '#4a8599',
      'line-width': 1.3,
      'line-dasharray': [3, 3],
    },
  },
  {
    'id': 'road-names',
    'type': 'symbol',
    'source': 'local',
    'source-layer': 'roads',
    'minzoom': 12,
    'filter': ['in', 'kind', 'highway', 'major_road', 'minor_road'],
    'layout': {
      'symbol-placement': 'line',
      'text-field': [
        'coalesce',
        ['get', 'name:en'],
        ['get', 'name'],
      ],
      'text-font': fonts,
      'text-size': 11,
      'text-padding': 20,
    },
    'paint': {
      'text-color': dark ? '#dce7d6' : '#505b48',
      'text-halo-color': dark ? '#20251d' : '#f2f7ec',
      'text-halo-width': 1.5,
    },
  },
];
