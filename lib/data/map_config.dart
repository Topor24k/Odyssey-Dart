/// The map tiles. CARTO's free tiles now answer every request with an
/// "API key required" image, so Odyssey uses MapTiler, with a key.
///
/// To get a key: sign up free at https://cloud.maptiler.com, open
/// Account → API keys, copy the default key and paste it below. In the key's
/// settings you can restrict it to this app: under "Allowed HTTP origins
/// or User-Agents", add `flutter_map (com.kayeen.odyssey)`, the name the
/// app sends with every tile request.
abstract final class MapConfig {
  static const maptilerKey = '4XvfTohIKfvbVK1Xmxo5';

  static bool get hasKey => maptilerKey.isNotEmpty;

  /// Raster tiles in a quiet style, light or dark — or satellite photos
  /// with place names on top. `{r}` becomes `@2x` on sharp screens.
  static String tileUrl({required bool dark, bool satellite = false}) =>
      satellite
      ? 'https://api.maptiler.com/maps/hybrid/256/{z}/{x}/{y}{r}.jpg'
            '?key=$maptilerKey'
      : 'https://api.maptiler.com/maps/${dark ? 'dataviz-dark' : 'dataviz'}'
            '/256/{z}/{x}/{y}{r}.png?key=$maptilerKey';

  static const attribution = '© MapTiler © OpenStreetMap contributors';
}
