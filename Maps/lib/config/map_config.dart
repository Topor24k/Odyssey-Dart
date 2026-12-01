/// All client map endpoints and credentials. Routing secrets belong in the proxy.
abstract final class MapConfig {
  static const maptilerKey = String.fromEnvironment(
    'MAPTILER_KEY',
    defaultValue: 'crXAGCNBDJaNGXDXOH4p',
  );
  static const routingBaseUrl = String.fromEnvironment(
    'ROUTING_BASE_URL',
    defaultValue: 'https://api.heigit.org/openrouteservice',
  );
  static const routingApiKey = String.fromEnvironment('ROUTING_API_KEY');
  static const routingProxyUrl = String.fromEnvironment('ROUTING_PROXY_URL');
  static bool? networkOverride;
  static bool get networkEnabled => networkOverride ?? _networkEnabled;
  static const _networkEnabled = bool.fromEnvironment(
    'MAP_NETWORK_ENABLED',
    defaultValue: true,
  );
  static const currentRoutingHost = 'api.heigit.org';
  static const maptilerBase = 'https://api.maptiler.com';
  static const geoNamesBase = 'https://www.geonames.org';
  static const externalMapsBase = 'https://www.google.com/maps/dir/';
  static const ipGeoPrimary = 'https://ipwho.is/';
  static const ipGeoBackup = 'https://get.geojs.io/v1/ip/geo.json';
  static const seaCountries = [
    'BN',
    'KH',
    'ID',
    'LA',
    'MY',
    'MM',
    'PH',
    'SG',
    'TH',
    'TL',
    'VN',
  ];
  static bool get hasRoutingConfig =>
      routingProxyUrl.isNotEmpty ||
      (routingBaseUrl.isNotEmpty && routingApiKey.isNotEmpty);
  static String tiles(bool satellite, {bool dark = false}) {
    if (satellite) {
      return '$maptilerBase/maps/hybrid/256/{z}/{x}/{y}.jpg?key=$maptilerKey';
    }
    final style = dark ? 'streets-v2-dark' : 'streets-v2';
    return '$maptilerBase/maps/$style/256/{z}/{x}/{y}.png?key=$maptilerKey';
  }
  static Uri externalDirections(double lat, double lng) => Uri.parse(
    externalMapsBase,
  ).replace(queryParameters: {'api': '1', 'destination': '$lat,$lng'});
}
