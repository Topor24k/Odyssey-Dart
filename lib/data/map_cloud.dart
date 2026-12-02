import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend.dart';

/// The map's saved data in Supabase for the signed-in account: pins,
/// photos, visited countries and the journey trail (see the
/// 20261203000000_map_data migration). Row-level security keeps pins,
/// visited countries and trails to their owner, and lets friends see map
/// photos.
class SupabaseMapCloud implements MapCloud {
  SupabaseMapCloud({required this.upload, this.client});

  /// Saves a photo to the media bucket (with its hidden details removed)
  /// and returns its public URL.
  final Future<String> Function(Uint8List bytes) upload;
  /// The client to use; the app's own by default.
  final SupabaseClient? client;

  SupabaseClient get _db => client ?? Backend.client;

  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw const AuthException('Not signed in.');
    return id;
  }

  static const _photoColumns =
      'id, owner_id, photo_url, lat, lng, country, '
      'taken_at';

  // Pins ─────────────────────────────────────────────────────────────────

  @override
  Future<List<MapPin>> loadPins() async {
    final rows = await _db
        .from('map_pins')
        .select('id, name, lat, lng, country, place_id')
        .eq('owner_id', _uid)
        .order('created_at');
    return [for (final r in rows) pinFromRow(r)];
  }

  @override
  Future<void> savePins(List<MapPin> pins) async {
    final uid = _uid;
    if (pins.isNotEmpty) {
      await _db.from('map_pins').upsert([
        for (final p in pins) pinRow(p, uid),
      ], onConflict: 'owner_id,id');
    }
    final keep = {for (final p in pins) p.id};
    final saved = await _db.from('map_pins').select('id').eq('owner_id', uid);
    final gone = [
      for (final r in saved)
        if (!keep.contains(r['id'])) r['id'] as String,
    ];
    if (gone.isNotEmpty) {
      await _db
          .from('map_pins')
          .delete()
          .eq('owner_id', uid)
          .inFilter('id', gone);
    }
  }

  // Photos ───────────────────────────────────────────────────────────────

  @override
  Future<List<GalleryPhoto>> loadMyPhotos() async {
    final uid = _uid;
    final rows = await _db
        .from('map_photos')
        .select(_photoColumns)
        .eq('owner_id', uid)
        .order('taken_at', ascending: false)
        .limit(500);
    return [for (final r in rows) photoFromRow(r, uid)];
  }

  /// Friends' photos: row-level security returns only friends' (and not
  /// anyone blocked either way).
  @override
  Future<List<GalleryPhoto>> loadFriendPhotos() async {
    final uid = _uid;
    final rows = await _db
        .from('map_photos')
        .select(_photoColumns)
        .neq('owner_id', uid)
        .order('taken_at', ascending: false)
        .limit(500);
    return [for (final r in rows) photoFromRow(r, uid)];
  }

  @override
  Future<GalleryPhoto> addPhoto(
    Uint8List jpeg, {
    required LatLng point,
    required String country,
    required DateTime takenAt,
  }) async {
    final uid = _uid;
    final url = await upload(jpeg);
    try {
      final row = await _db
          .from('map_photos')
          .insert({
            'owner_id': uid,
            'photo_url': url,
            'lat': point.latitude,
            'lng': point.longitude,
            'country': country,
            'taken_at': takenAt.toUtc().toIso8601String(),
          })
          .select(_photoColumns)
          .single();
      return photoFromRow(row, uid);
    } on Object {
      await _removeFile(url, uid); // Don't leave the file behind.
      rethrow;
    }
  }

  @override
  Future<void> deletePhoto(GalleryPhoto photo) async {
    final uid = _uid;
    await _db
        .from('map_photos')
        .delete()
        .eq('id', photo.id)
        .eq('owner_id', uid);
    await _removeFile(photo.fullUrl, uid);
  }

  /// Removes a file from your folder of the media bucket. Best effort: a
  /// leftover file is harmless, and goes when the account does.
  Future<void> _removeFile(String url, String uid) async {
    final path = mediaPath(url);
    if (path == null || !path.startsWith('$uid/')) return;
    try {
      await _db.storage.from(Backend.mediaBucket).remove([path]);
    } on Object {
      // Kept; removed with the account.
    }
  }

  // Visited countries ────────────────────────────────────────────────────

  @override
  Future<Set<String>> loadVisited() async {
    final rows = await _db
        .from('map_visited_countries')
        .select('country')
        .eq('owner_id', _uid);
    return {for (final r in rows) r['country'] as String};
  }

  @override
  Future<void> saveVisited(Set<String> countries) async {
    final uid = _uid;
    if (countries.isNotEmpty) {
      await _db
          .from('map_visited_countries')
          .upsert(
            [
              for (final c in countries) {'owner_id': uid, 'country': c},
            ],
            onConflict: 'owner_id,country',
            ignoreDuplicates: true,
          );
    }
    final saved = await _db
        .from('map_visited_countries')
        .select('country')
        .eq('owner_id', uid);
    final gone = [
      for (final r in saved)
        if (!countries.contains(r['country'])) r['country'] as String,
    ];
    if (gone.isNotEmpty) {
      await _db
          .from('map_visited_countries')
          .delete()
          .eq('owner_id', uid)
          .inFilter('country', gone);
    }
  }

  // Journey trail ────────────────────────────────────────────────────────

  @override
  Future<MapTrail?> loadTrail() async {
    final row = await _db
        .from('map_trails')
        .select('points, photos, saved_at')
        .eq('owner_id', _uid)
        .maybeSingle();
    return row == null ? null : trailFromRow(row);
  }

  @override
  Future<void> saveTrail(MapTrail trail) =>
      _db.from('map_trails').upsert(trailRow(trail, _uid));

  // Rows ↔ the map's models (public for tests) ───────────────────────────

  static Map<String, Object?> pinRow(MapPin p, String uid) => {
    'owner_id': uid,
    'id': p.id,
    'name': p.name,
    'lat': p.point.latitude,
    'lng': p.point.longitude,
    'country': p.country,
    'place_id': p.placeId,
  };

  static MapPin pinFromRow(Map<String, dynamic> r) => MapPin.fromJson({
    'id': r['id'],
    'name': r['name'],
    'lat': r['lat'],
    'lng': r['lng'],
    'country': r['country'] ?? '',
    'placeId': r['place_id'],
  });

  /// Your own photos are `'me'`, as the map expects; friends keep their id.
  static GalleryPhoto photoFromRow(Map<String, dynamic> r, String uid) {
    final owner = r['owner_id'] as String;
    final url = r['photo_url'] as String;
    return GalleryPhoto(
      id: r['id'] as String,
      userId: owner == uid ? 'me' : owner,
      thumbUrl: url,
      fullUrl: url,
      lat: (r['lat'] as num).toDouble(),
      lng: (r['lng'] as num).toDouble(),
      takenAt: DateTime.parse(r['taken_at'] as String),
      country: r['country'] as String,
    );
  }

  static Map<String, Object?> trailRow(MapTrail t, String uid) => {
    'owner_id': uid,
    'points': [
      for (final p in t.points) [p.latitude, p.longitude],
    ],
    'photos': t.photos,
    'saved_at': t.savedAt.toUtc().toIso8601String(),
  };

  static MapTrail trailFromRow(Map<String, dynamic> r) => MapTrail(
    points: [
      for (final p in (r['points'] as List).cast<List>())
        LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ],
    photos: {
      for (final e in (r['photos'] as Map).entries)
        e.key as String: (e.value as num).toInt(),
    },
    savedAt: DateTime.parse(r['saved_at'] as String),
  );

  /// The file path inside the media bucket for one of its public URLs.
  static String? mediaPath(String url) {
    const marker = '/storage/v1/object/public/${Backend.mediaBucket}/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    return Uri.decodeComponent(url.substring(i + marker.length));
  }
}
