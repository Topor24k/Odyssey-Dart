import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../gallery/gallery_photo.dart';
import '../models/sea_region.dart';
import '../routing/routing_provider.dart';
import 'map_location.dart';

class JourneyTrailController extends ChangeNotifier {
  JourneyTrailController({MapLocation? location})
    : location = location ?? DeviceMapLocation.shared;
  static final shared = JourneyTrailController()..load();
  final MapLocation location;
  final _points = <LatLng>[];
  final _photos = <String, int>{};
  List<LatLng> get points => List.unmodifiable(_points);
  Map<String, int> get attachedPhotos => Map.unmodifiable(_photos);
  bool recording = false, _disposed = false, _starting = false;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String? error;
  StreamSubscription<LatLng>? _subscription;
  Future<void> _writes = Future.value();
  Future<void> load() async {
    try {
      final text = (await SharedPreferences.getInstance()).getString(
        'odyssey.map.trail.v1',
      );
      if (text == null || recording) return;
      final data = jsonDecode(text) as Map<String, Object?>;
      final loaded = (data['points'] as List<Object?>)
          .take(20000)
          .map((v) {
            final p = v as List<Object?>;
            return LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble());
          })
          .where(odysseySeaBounds.contains)
          .toList();
      if (recording) return;
      _points
        ..clear()
        ..addAll(loaded);
      _photos
        ..clear()
        ..addAll(
          (data['photos'] as Map<String, Object?>).map(
            (k, v) => MapEntry(k, v as int),
          ),
        );
      _notify();
    } on Object {
      error = 'Saved trail could not be read.';
      _notify();
    }
  }

  Future<void> start() async {
    if (recording || _starting || _disposed) return;
    _starting = true;
    error = null;
    LatLng? point;
    try {
      point = await location.current();
    } on Object {
      point = null;
    }
    _starting = false;
    if (_disposed) return;
    if (point == null || !odysseySeaBounds.contains(point)) {
      error =
          'Location unavailable. Enable permission inside Southeast Asia to record a trail.';
      _notify();
      return;
    }
    _points
      ..clear()
      ..add(point);
    _photos.clear();
    recording = true;
    _notify();
    try {
      _subscription = location.watch().listen(
        (p) {
          if (!recording || !odysseySeaBounds.contains(p)) return;
          if (_points.length >= 20000) {
            unawaited(stop());
            return;
          }
          if (haversineMetres(_points.last, p) < 10) return;
          _points.add(p);
          _notify();
          if (_points.length % 10 == 0) unawaited(_save());
        },
        onError: (Object _) {
          error = 'Location recording stopped.';
          unawaited(stop());
        },
      );
    } on Object {
      recording = false;
      error = 'Location recording could not start.';
      _notify();
    }
    await _save();
  }

  Future<void> stop() async {
    recording = false;
    await _subscription?.cancel();
    _subscription = null;
    await _save();
    _notify();
  }

  Future<void> attachPhoto(GalleryPhoto photo) async {
    if (_points.isEmpty) {
      error = 'Record a trail before attaching a photo.';
      _notify();
      return;
    }
    var best = 0;
    var distance = double.infinity;
    for (var i = 0; i < _points.length; i++) {
      final d = haversineMetres(_points[i], LatLng(photo.lat, photo.lng));
      if (d < distance) {
        distance = d;
        best = i;
      }
    }
    _photos[photo.id] = best;
    await _save();
    _notify();
  }

  Future<void> _save() {
    final text = jsonEncode({
      'points': [
        for (final p in _points) [p.latitude, p.longitude],
      ],
      'photos': _photos,
    });
    _writes = _writes.then((_) async {
      try {
        await (await SharedPreferences.getInstance()).setString(
          'odyssey.map.trail.v1',
          text,
        );
      } on Object {
        error = 'Trail could not be saved on this device.';
      }
    });
    return _writes;
  }

  @override
  void dispose() {
    _disposed = true;
    recording = false;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
