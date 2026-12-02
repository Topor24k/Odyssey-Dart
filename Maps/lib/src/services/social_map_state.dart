import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/map_config.dart';
import '../gallery/gallery_photo.dart';
import '../models/map_pin.dart';
import '../models/sea_region.dart';
import '../routing/routing_provider.dart';
import 'journey_trail.dart';
import 'map_cloud.dart';

/// Approximate centroids for the 11 Southeast Asian countries, used as a fast
/// offline fallback to tag captured photos when no place country is supplied.
const _countryCentroids = <String, LatLng>{
  'BN': LatLng(4.5353, 114.7277),
  'KH': LatLng(12.5657, 104.9910),
  'ID': LatLng(-2.5489, 118.0149),
  'LA': LatLng(19.8563, 102.4955),
  'MY': LatLng(4.2105, 101.9758),
  'MM': LatLng(21.9162, 95.9560),
  'PH': LatLng(12.8797, 121.7740),
  'SG': LatLng(1.3521, 103.8198),
  'TH': LatLng(15.8700, 100.9925),
  'TL': LatLng(-8.8742, 125.7275),
  'VN': LatLng(14.0583, 108.2772),
};

String detectSeaCountry(LatLng point) {
  var best = 'PH';
  var minDist = double.infinity;
  for (final e in _countryCentroids.entries) {
    final d = haversineMetres(point, e.value);
    if (d < minDist) {
      minDist = d;
      best = e.key;
    }
  }
  return best;
}

class SocialMapState extends ChangeNotifier {
  SocialMapState({this.persist = true});
  static final shared = SocialMapState()..load();

  static const _visitedKey = 'odyssey.map.visited.v1';
  static const _visitedPendingKey = 'odyssey.map.visited.pending';
  static const _galleryKey = 'odyssey.map.gallery.v1';

  /// Set once this device's map data has been merged into the account.
  static const _syncedKey = 'odyssey.map.cloud.v1';

  final bool persist;
  final Set<String> _visited = <String>{};
  final List<GalleryPhoto> _localPhotos = <GalleryPhoto>[];
  final List<GalleryPhoto> _friendPhotos = <GalleryPhoto>[];
  LocationPrivacy _privacy = LocationPrivacy.approx1km;
  bool _friendsOnly = false;
  Set<String> _friendIds = <String>{};
  Map<String, String> _names = const {};

  /// Why the last sync with the account didn't finish, if it didn't.
  String? syncProblem;
  bool _playing = false;
  int _playbackIndex = 0;
  Timer? _playbackTimer;
  bool _disposed = false;

  Set<String> get visitedCountries => Set.unmodifiable(_visited);
  int get visitedCount => _visited.length;
  int get totalCountries => MapConfig.seaCountries.length;

  /// Your photos: saved to your account when signed in, plus any still
  /// waiting to upload.
  List<GalleryPhoto> get localPhotos => List.unmodifiable(_localPhotos);

  /// Photos your friends shared (signed in only).
  List<GalleryPhoto> get friendPhotos => List.unmodifiable(_friendPhotos);

  /// A person's name for labels: "You", a friend's name, or "Friend".
  String nameOf(String userId) =>
      userId == 'me' ? 'You' : (_names[userId] ?? 'Friend');
  LocationPrivacy get privacy => _privacy;
  bool get privacyBlurEnabled => _privacy == LocationPrivacy.approx1km;
  bool get friendsOnly => _friendsOnly;
  Set<String> get friendIds => Set.unmodifiable(_friendIds);
  bool get playing => _playing;
  int get playbackIndex => _playbackIndex;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final visited = prefs.getStringList(_visitedKey);
      if (visited != null) {
        _visited
          ..clear()
          ..addAll(visited.where(MapConfig.seaCountries.contains));
      }
      final blur = prefs.getBool('odyssey.map.privacy.v1');
      if (blur != null) {
        _privacy = blur ? LocationPrivacy.approx1km : LocationPrivacy.exact;
      }
      final rawPhotos = prefs.getString(_galleryKey);
      if (rawPhotos != null) {
        final decoded = jsonDecode(rawPhotos) as List<Object?>;
        _localPhotos
          ..clear()
          ..addAll(
            decoded.whereType<Map<String, Object?>>().map((m) {
              return GalleryPhoto(
                id: m['id'] as String,
                userId: (m['userId'] as String?) ?? 'me',
                thumbUrl: m['thumbUrl'] as String,
                fullUrl: m['fullUrl'] as String,
                lat: (m['lat'] as num).toDouble(),
                lng: (m['lng'] as num).toDouble(),
                takenAt: DateTime.parse(m['takenAt'] as String),
                country: (m['country'] as String?) ?? 'PH',
              );
            }),
          );
      }
      _notify();
    } on Object {
      /* Storage is optional. */
    }
    await _syncWithCloud();
  }

  /// A photo taken on this phone that hasn't reached the account yet.
  static bool _waiting(GalleryPhoto p) => p.thumbUrl.startsWith('data:');

  /// Brings this device and the signed-in account into step: uploads
  /// photos taken offline, then takes the account's photos and visited
  /// countries, and friends' shared photos.
  Future<void> _syncWithCloud() async {
    final cloud = MapCloud.current;
    if (cloud == null || !persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final photo in [..._localPhotos.where(_waiting)]) {
        await _upload(photo, cloud);
      }
      final mine = await cloud.loadMyPhotos();
      final friends = await cloud.loadFriendPhotos();
      final saved = await cloud.loadVisited();
      final firstSync = !prefs.containsKey(_syncedKey);
      final Set<String> visited;
      if ((prefs.getBool(_visitedPendingKey) ?? false) || firstSync) {
        // Changes made offline (or before this account) win, merged in.
        visited = firstSync ? {...saved, ..._visited} : {..._visited};
        visited.retainWhere(MapConfig.seaCountries.contains);
        await cloud.saveVisited(visited);
        await prefs.remove(_visitedPendingKey);
      } else {
        visited = saved;
      }
      if (MapCloud.current != cloud) return; // Signed out meanwhile.
      final waiting = _localPhotos.where(_waiting).toList();
      _localPhotos
        ..clear()
        ..addAll([...waiting, ...mine]);
      _friendPhotos
        ..clear()
        ..addAll(friends.where((p) => p.userId != 'me'));
      _visited
        ..clear()
        ..addAll(visited);
      await prefs.setBool(_syncedKey, true);
      syncProblem = null;
      _notify();
      await _savePhotos();
      await _saveVisitedLocally();
    } on Object {
      syncProblem =
          "Your map photos couldn't sync. They're safe on this phone and "
          'will upload when you are back online.';
      _notify();
    }
  }

  /// Uploads one waiting photo and swaps it for the saved one. With the
  /// privacy blur on, only the ~1 km location leaves the phone.
  Future<void> _upload(GalleryPhoto photo, MapCloud cloud) async {
    final comma = photo.fullUrl.indexOf(',');
    if (comma < 0) return;
    final Uint8List bytes = base64Decode(photo.fullUrl.substring(comma + 1));
    final saved = await cloud.addPhoto(
      bytes,
      point: blurLocation(LatLng(photo.lat, photo.lng), _privacy),
      country: photo.country,
      takenAt: photo.takenAt,
    );
    final i = _localPhotos.indexWhere((p) => p.id == photo.id);
    if (i >= 0) _localPhotos[i] = saved;
    await JourneyTrailController.shared.renamePhoto(photo.id, saved.id);
  }

  /// Sends anything still waiting (photos, visited countries). Returns
  /// whether everything reached the account.
  Future<bool> flush() async {
    final cloud = MapCloud.current;
    if (cloud == null) return true;
    try {
      for (final photo in [..._localPhotos.where(_waiting)]) {
        await _upload(photo, cloud);
      }
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_visitedPendingKey) ?? false) {
        await cloud.saveVisited({..._visited});
        await prefs.remove(_visitedPendingKey);
      }
      await _savePhotos();
      return true;
    } on Object {
      return false;
    }
  }

  /// Forgets this account's map data on this device, e.g. at sign-out.
  Future<void> forget() async {
    stopPlayback();
    _visited.clear();
    _localPhotos.clear();
    _friendPhotos.clear();
    _friendIds = <String>{};
    _names = const {};
    syncProblem = null;
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in [
        _visitedKey,
        _visitedPendingKey,
        _galleryKey,
        _syncedKey,
      ]) {
        await prefs.remove(key);
      }
    } on Object {
      /* Nothing more to clear. */
    }
  }

  Future<void> _saveVisited() async {
    await _saveVisitedLocally();
    final cloud = MapCloud.current;
    if (cloud == null || !persist) return;
    try {
      await cloud.saveVisited({..._visited});
      await (await SharedPreferences.getInstance()).remove(_visitedPendingKey);
    } on Object {
      try {
        await (await SharedPreferences.getInstance()).setBool(
          _visitedPendingKey,
          true,
        );
      } on Object {
        /* Ignore storage failures. */
      }
    }
  }

  Future<void> _saveVisitedLocally() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_visitedKey, _visited.toList()..sort());
    } on Object {
      /* Ignore storage failures. */
    }
  }

  Future<void> _savePhotos() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _galleryKey,
        jsonEncode([
          for (final p in _localPhotos.take(40))
            {
              'id': p.id,
              'userId': p.userId,
              'thumbUrl': p.thumbUrl,
              'fullUrl': p.fullUrl,
              'lat': p.lat,
              'lng': p.lng,
              'takenAt': p.takenAt.toIso8601String(),
              'country': p.country,
            },
        ]),
      );
    } on Object {
      /* Ignore storage failures. */
    }
  }

  Future<void> toggleVisited(String countryCode) async {
    if (!MapConfig.seaCountries.contains(countryCode)) return;
    if (!_visited.remove(countryCode)) _visited.add(countryCode);
    _notify();
    await _saveVisited();
  }

  void syncVisitedFromData(List<GalleryPhoto> photos, List<MapPin> pins) {
    var changed = false;
    for (final photo in photos) {
      if (MapConfig.seaCountries.contains(photo.country) &&
          _visited.add(photo.country)) {
        changed = true;
      }
    }
    for (final pin in pins) {
      if (odysseySeaBounds.contains(pin.point)) {
        final code = detectSeaCountry(pin.point);
        if (_visited.add(code)) changed = true;
      }
    }
    if (changed) {
      _notify();
      unawaited(_saveVisited());
    }
  }

  Future<void> setPrivacyBlur(bool enabled) async {
    final next = enabled ? LocationPrivacy.approx1km : LocationPrivacy.exact;
    if (_privacy == next) return;
    _privacy = next;
    _notify();
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('odyssey.map.privacy.v1', enabled);
    } on Object {
      /* Ignore storage failures. */
    }
  }

  void setFriendsOnly(bool value) {
    if (_friendsOnly == value) return;
    _friendsOnly = value;
    _notify();
  }

  void setFriendIds(Iterable<String> ids) {
    final next = ids.toSet();
    if (setEquals(next, _friendIds)) return;
    _friendIds = next;
    _notify();
  }

  /// Your friends, by id, with their names for photo labels.
  void setFriends(Map<String, String> namesById) {
    if (setEquals(namesById.keys.toSet(), _friendIds) &&
        mapEquals(namesById, _names)) {
      return;
    }
    _friendIds = namesById.keys.toSet();
    _names = Map.unmodifiable(namesById);
    _notify();
  }

  Future<void> addLocalPhoto(GalleryPhoto photo) async {
    _localPhotos.insert(0, photo);
    if (MapConfig.seaCountries.contains(photo.country)) {
      _visited.add(photo.country);
      unawaited(_saveVisited());
    }
    _notify();
    await _savePhotos();
    final cloud = MapCloud.current;
    if (cloud != null && persist && _waiting(photo)) {
      unawaited(_uploadInBackground(photo, cloud));
    }
  }

  Future<void> _uploadInBackground(GalleryPhoto photo, MapCloud cloud) async {
    try {
      await _upload(photo, cloud);
      syncProblem = null;
      _notify();
      await _savePhotos();
    } on Object {
      syncProblem =
          'That photo is saved on this phone. It will upload to your account '
          'when you are back online.';
      _notify();
    }
  }

  Future<void> deleteLocalPhoto(String id) async {
    final index = _localPhotos.indexWhere((p) => p.id == id);
    if (index < 0) return;
    final photo = _localPhotos.removeAt(index);
    _notify();
    await _savePhotos();
    final cloud = MapCloud.current;
    if (cloud == null || !persist || _waiting(photo)) return;
    try {
      await cloud.deletePhoto(photo);
    } on Object {
      // Not deleted from the account: put it back and say so.
      _localPhotos.insert(index.clamp(0, _localPhotos.length), photo);
      syncProblem =
          "That photo couldn't be deleted. Check your connection and try "
          'again.';
      _notify();
      await _savePhotos();
    }
  }

  void startPlayback(int totalSteps, void Function(int index) onStep) {
    stopPlayback();
    if (totalSteps <= 0) return;
    _playing = true;
    _playbackIndex = 0;
    onStep(0);
    _notify();
    if (totalSteps == 1) {
      _playing = false;
      _notify();
      return;
    }
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 800), (_) {
      if (_disposed || !_playing) {
        stopPlayback();
        return;
      }
      if (_playbackIndex + 1 >= totalSteps) {
        stopPlayback();
        return;
      }
      _playbackIndex++;
      onStep(_playbackIndex);
      _notify();
    });
  }

  void seekPlayback(int index, void Function(int index) onStep) {
    _playbackIndex = index;
    onStep(index);
    _notify();
  }

  void stopPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = null;
    if (_playing) {
      _playing = false;
      _notify();
    }
  }

  String shareLocationUrl(LatLng point, {String? label}) {
    final safe = blurLocation(point, _privacy);
    return Uri.https('odyssey.app', '/map', {
      'lat': safe.latitude.toStringAsFixed(5),
      'lng': safe.longitude.toStringAsFixed(5),
      if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
      'privacy': _privacy.name,
    }).toString();
  }

  String buildTrailShareText(List<LatLng> points, int attachedPhotoCount) {
    if (points.isEmpty) return '';
    var metres = 0.0;
    for (var i = 1; i < points.length; i++) {
      metres += haversineMetres(points[i - 1], points[i]);
    }
    final start = blurLocation(points.first, _privacy);
    final end = blurLocation(points.last, _privacy);
    final privacyNote = privacyBlurEnabled
        ? ' (~1 km privacy blur applied)'
        : ' (exact coordinates)';
    return 'Odyssey Journey Trail$privacyNote\n'
        'Distance: ${(metres / 1000).toStringAsFixed(2)} km · '
        '${points.length} track points · $attachedPhotoCount attached photos\n'
        'Start: ${start.latitude.toStringAsFixed(4)}, ${start.longitude.toStringAsFixed(4)}\n'
        'End: ${end.latitude.toStringAsFixed(4)}, ${end.longitude.toStringAsFixed(4)}\n'
        '${shareLocationUrl(points.last, label: 'Journey Trail')}';
  }

  @override
  void dispose() {
    _disposed = true;
    _playbackTimer?.cancel();
    super.dispose();
  }
}
