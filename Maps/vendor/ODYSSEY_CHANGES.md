# Local renderer change

`flutter_map_vector_tiles` 2.12.0, from pub.dev, BSD 3-Clause (license retained).
Upstream: https://github.com/JonasGrunau/flutter-map-vector-tiles

Odyssey adds `VectorTileLayer.panBuffer`, defaulting to zero, and uses it in
`GridLayout.forCamera`. This exposes the upstream fixed one-tile buffer as a
configuration option. A `debugTileProgress()` test helper reports current tile
completion, so render tests cannot accept a partly drawn viewport. The platform
text fallback uses the style's `text-font` stack when no debug override exists,
allowing Odyssey's bundled SEA fonts to render offline. A provider
`onDecodeError()` hook in `TileStore` exposes MVT decoding failures to the local
map's Retry UI instead of silently leaving a blank map. All other renderer code
is retained unchanged. Odyssey bounds decoded/chunk caches and
sizes its capped raster cache for one viewport plus headroom. No network tile
providers are used.

The Odyssey provider inflates gzip tiles on web before returning MVT bytes;
native workers retain the renderer's existing off-thread gzip handling. The
compressed asset chunks and their cache remain unchanged.
