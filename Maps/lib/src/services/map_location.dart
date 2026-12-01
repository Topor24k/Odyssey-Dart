import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../config/map_config.dart';

abstract class MapLocation {
  Future<LatLng?> current({bool requestPermission = true});
  Stream<LatLng> watch();
}

class DeviceMapLocation implements MapLocation {
  DeviceMapLocation({http.Client? client}) : _client = client;
  static final shared = DeviceMapLocation();

  final http.Client? _client;

  /// Human-readable reason for the most recent location failure, if any.
  String? lastError;

  @override
  Future<LatLng?> current({bool requestPermission = true}) async {
    lastError = null;
    try {
      if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
        lastError =
            'Location services are turned off. Enable Location in device settings.';
        return await _ipFallback();
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        lastError =
            'Location permission denied. Allow Location access in your browser/app settings.';
        return null;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return LatLng(p.latitude, p.longitude);
    } on TimeoutException {
      final cached = await _lastKnownFallback();
      if (cached != null) return cached;
      final ip = await _ipFallback();
      if (ip != null) return ip;
      lastError =
          'Location request timed out. Ensure Windows/browser Location Services are enabled.';
      return null;
    } on Object {
      final cached = await _lastKnownFallback();
      if (cached != null) return cached;
      final ip = await _ipFallback();
      if (ip != null) return ip;
      lastError =
          'Location unavailable. Check browser permission and OS Location Services.';
      return null;
    }
  }

  Future<LatLng?> _lastKnownFallback() async {
    if (kIsWeb) return null;
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return LatLng(last.latitude, last.longitude);
    } on Object {
      /* Ignore fallback error. */
    }
    return null;
  }

  /// Desktop/web browsers without hardware GPS frequently fail with
  /// POSITION_UNAVAILABLE even when permission is granted. Fall back to a
  /// city-level HTTPS IP geolocation lookup when network access is enabled.
  Future<LatLng?> _ipFallback() async {
    if (!MapConfig.networkEnabled) return null;
    final client = _client ?? http.Client();
    try {
      for (final endpoint in [MapConfig.ipGeoPrimary, MapConfig.ipGeoBackup]) {
        try {
          final response = await client
              .get(Uri.parse(endpoint))
              .timeout(const Duration(seconds: 5));
          if (response.statusCode != 200) continue;
          final raw = jsonDecode(response.body);
          if (raw is! Map<String, Object?>) continue;
          final lat = _parseCoord(raw['latitude']);
          final lng = _parseCoord(raw['longitude']);
          if (lat != null &&
              lng != null &&
              lat.abs() <= 90 &&
              lng.abs() <= 180) {
            lastError = null;
            return LatLng(lat, lng);
          }
        } on Object {
          /* Try next IP-geolocation endpoint. */
        }
      }
    } finally {
      if (_client == null) client.close();
    }
    return null;
  }

  static double? _parseCoord(Object? value) {
    if (value is num && value.isFinite) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return null;
  }

  @override
  Stream<LatLng> watch() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.medium,
      distanceFilter: 10,
    ),
  ).map((p) => LatLng(p.latitude, p.longitude));
}
