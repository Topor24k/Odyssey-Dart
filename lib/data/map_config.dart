/// Where the maps come from.
///
/// The everyday map is OpenFreeMap (https://openfreemap.org): free, no key,
/// no sign-up and no limit on how many people use it, so it works for every
/// user of the app, however many there are.
///
/// Satellite photos come from MapTiler, which needs the key below. Its free
/// plan allows 100,000 requests a month across everyone, then pauses until
/// the next month, so satellite is only used when someone turns it on (and
/// asks for big 512px tiles, a quarter of the requests of small ones). Watch
/// the usage at https://cloud.maptiler.com. In the key's settings you can
/// restrict it to this app: under "Allowed HTTP origins or User-Agents", add
/// `flutter_map (com.kayeen.odyssey)`, the name the app sends with every tile
/// request.
abstract final class MapConfig {
  /// OpenFreeMap's quiet styles: Positron by day, Dark by night.
  static String styleUrl({required bool dark}) =>
      'https://tiles.openfreemap.org/styles/${dark ? 'dark' : 'positron'}';

  static const openFreeMapCredit =
      'OpenFreeMap © OpenMapTiles · Data from OpenStreetMap';

  static const maptilerKey = '4XvfTohIKfvbVK1Xmxo5';

  /// Satellite photos with place names on top, in 512px tiles. `{r}`
  /// becomes `@2x` on sharp screens.
  static const satelliteUrl =
      'https://api.maptiler.com/maps/hybrid/{z}/{x}/{y}{r}.jpg'
      '?key=$maptilerKey';

  /// A plain map from MapTiler, used only if OpenFreeMap can't be reached.
  static String backupUrl({required bool dark}) =>
      'https://api.maptiler.com/maps/${dark ? 'dataviz-dark' : 'dataviz'}'
      '/{z}/{x}/{y}{r}.png?key=$maptilerKey';

  static const maptilerCredit = '© MapTiler © OpenStreetMap contributors';
}
