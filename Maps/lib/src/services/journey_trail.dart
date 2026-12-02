import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../gallery/gallery_photo.dart';
import '../models/sea_region.dart';
import '../routing/routing_provider.dart';
import 'map_cloud.dart';
import 'map_location.dart';

class JourneyTrailController extends ChangeNotifier {
  JourneyTrailController({MapLocation? location, MapCloud? Function()? cloud})
    : location = location ?? DeviceMapLocation.shared,
      _cloud = cloud ?? (() => MapCloud.current);
  static final shared = JourneyTrailController()..load();
  static const _key = 'odyssey.map.trail.v1';
  final MapLocation location;
  final MapCloud? Function() _cloud;

  /// When the device copy was last saved.
  DateTime? _savedAt;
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
    await _loadLocal();
    await _syncWithCloud();
  }

  Future<void> _loadLocal() async {
    try {
      final text = (await SharedPreferences.getInstance()).getString(_key);
      if (text == null || recording) return;
      final data = jsonDecode(text) as Map<String, Object?>;
      _savedAt = DateTime.tryParse(data['savedAt'] as String? ?? '');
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

  /// Takes the account's trail if it is newer, or sends this device's.
  Future<void> _syncWithCloud() async {
    final cloud = _cloud();
    if (cloud == null || recording) return;
    try {
      final saved = await cloud.loadTrail();
      if (recording || _cloud() != cloud) return;
      final local = _savedAt;
      if (saved != null && (local == null || saved.savedAt.isAfter(local))) {
        _points
          ..clear()
          ..addAll(saved.points.where(odysseySeaBounds.contains).take(20000));
        _photos
          ..clear()
          ..addAll(saved.photos);
        _savedAt = saved.savedAt;
        await _saveLocal();
        _notify();
      } else if (local != null &&
          _points.isNotEmpty &&
          (saved == null || local.isAfter(saved.savedAt))) {
        await cloud.saveTrail(_trail(local));
      }
    } on Object {
      /* Offline: the device copy stays, and syncs next time. */
    }
  }

  MapTrail _trail(DateTime at) => MapTrail(
    points: List.unmodifiable(_points),
    photos: Map.unmodifiable(_photos),
    savedAt: at,
  );

  /// A photo uploaded to the account has a new id; keep its place.
  Future<void> renamePhoto(String from, String to) async {
    final index = _photos.remove(from);
    if (index == null) return;
    _photos[to] = index;
    await _save();
  }

  /// Sends the trail if this device has a newer one. Returns whether the
  /// account is up to date.
  Future<bool> flush() async {
    final cloud = _cloud();
    final local = _savedAt;
    if (cloud == null || local == null || _points.isEmpty) return true;
    try {
      await cloud.saveTrail(_trail(local));
      return true;
    } on Object {
      return false;
    }
  }

  /// Forgets the trail on this device, e.g. when someone signs out.
  Future<void> forget() async {
    recording = false;
    await _subscription?.cancel();
    _subscription = null;
    _points.clear();
    _photos.clear();
    _savedAt = null;
    error = null;
    _notify();
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } on Object {
      /* Nothing more to clear. */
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
          if (_points.length % 10 == 0) {
            unawaited(_save(toCloud: _points.length % 50 == 0));
          }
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

  /// Saves on this device, then (unless [toCloud] is false) to the
  /// signed-in account. An account save that fails is sent on next load.
  Future<void> _save({bool toCloud = true}) {
    final at = DateTime.now().toUtc();
    _savedAt = at;
    final trail = _trail(at);
    _writes = _writes.then((_) async {
      await _saveLocal();
      final cloud = _cloud();
      if (!toCloud || cloud == null) return;
      try {
        await cloud.saveTrail(trail);
      } on Object {
        /* Kept on this device; synced on the next load. */
      }
    });
    return _writes;
  }

  Future<void> _saveLocal() async {
    final text = jsonEncode({
      'points': [
        for (final p in _points) [p.latitude, p.longitude],
      ],
      'photos': _photos,
      if (_savedAt != null) 'savedAt': _savedAt!.toIso8601String(),
    });
    try {
      await (await SharedPreferences.getInstance()).setString(_key, text);
    } on Object {
      error = 'Trail could not be saved on this device.';
    }
  }

  @override
  void dispose() {
    _disposed = true;
    recording = false;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
