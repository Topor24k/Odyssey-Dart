import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jpegDataUrl = 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';

/// An account in memory. [offline] makes every call fail, like no signal.
class FakeCloud implements MapCloud {
  bool offline = false;
  List<MapPin> pins = [];
  final photos = <GalleryPhoto>[];
  final friendPhotos = <GalleryPhoto>[];
  final uploads = <(Uint8List, LatLng)>[];
  final deleted = <String>[];
  Set<String> visited = {};
  MapTrail? trail;

  void _check() {
    if (offline) throw StateError('offline');
  }

  @override
  Future<List<MapPin>> loadPins() async {
    _check();
    return [...pins];
  }

  @override
  Future<void> savePins(List<MapPin> next) async {
    _check();
    pins = [...next];
  }

  @override
  Future<List<GalleryPhoto>> loadMyPhotos() async {
    _check();
    return [...photos];
  }

  @override
  Future<List<GalleryPhoto>> loadFriendPhotos() async {
    _check();
    return [...friendPhotos];
  }

  @override
  Future<GalleryPhoto> addPhoto(
    Uint8List jpeg, {
    required LatLng point,
    required String country,
    required DateTime takenAt,
  }) async {
    _check();
    uploads.add((jpeg, point));
    final photo = GalleryPhoto(
      id: 'cloud-${uploads.length}',
      userId: 'me',
      thumbUrl: 'https://example.test/${uploads.length}.jpg',
      fullUrl: 'https://example.test/${uploads.length}.jpg',
      lat: point.latitude,
      lng: point.longitude,
      takenAt: takenAt,
      country: country,
    );
    photos.insert(0, photo);
    return photo;
  }

  @override
  Future<void> deletePhoto(GalleryPhoto photo) async {
    _check();
    deleted.add(photo.id);
    photos.removeWhere((p) => p.id == photo.id);
  }

  @override
  Future<Set<String>> loadVisited() async {
    _check();
    return {...visited};
  }

  @override
  Future<void> saveVisited(Set<String> countries) async {
    _check();
    visited = {...countries};
  }

  @override
  Future<MapTrail?> loadTrail() async {
    _check();
    return trail;
  }

  @override
  Future<void> saveTrail(MapTrail next) async {
    _check();
    trail = next;
  }
}

GalleryPhoto _camera(String id, LatLng point) => GalleryPhoto(
  id: id,
  userId: 'me',
  thumbUrl: _jpegDataUrl,
  fullUrl: _jpegDataUrl,
  lat: point.latitude,
  lng: point.longitude,
  takenAt: DateTime.utc(2026, 12, 1, 8),
  country: 'PH',
);

/// Lets background uploads finish.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCloud cloud;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
  });
  tearDown(() => MapCloud.current = null);

  group('Saved pins', () {
    const pin = MapPin(
      id: '1',
      name: 'Kawasan Falls',
      point: LatLng(9.8, 123.37),
    );

    test('save to the phone and the account; load from the account', () async {
      final repo = SyncedPinRepository(cloud: () => cloud);
      await repo.save([pin]);
      expect(cloud.pins.single.name, 'Kawasan Falls');
      expect(await PreferencesPinRepository().load(), hasLength(1));

      cloud.pins = [
        pin,
        const MapPin(id: '2', name: 'Coron', point: LatLng(12, 120.2)),
      ];
      expect((await repo.load()).map((p) => p.name), [
        'Kawasan Falls',
        'Coron',
      ]);
    });

    test('a pin saved offline is kept and sent on the next load', () async {
      final repo = SyncedPinRepository(cloud: () => cloud);
      cloud.offline = true;
      await repo.save([pin]); // No error: it is safe on the phone.
      expect(cloud.pins, isEmpty);
      expect(await repo.load(), hasLength(1)); // Offline: the phone's copy.

      cloud.offline = false;
      expect(await repo.load(), hasLength(1));
      expect(cloud.pins.single.id, '1');
    });

    test('without an account, pins stay on the phone', () async {
      final repo = SyncedPinRepository(cloud: () => null);
      await repo.save([pin]);
      expect(await repo.load(), hasLength(1));
    });
  });

  group('Gallery photos', () {
    const spot = LatLng(9.80412, 123.37193);

    test('a camera photo uploads with only its ~1 km location', () async {
      MapCloud.current = cloud;
      final social = SocialMapState();
      await social.addLocalPhoto(_camera('cam:1', spot));
      await _settle();

      expect(cloud.uploads, hasLength(1));
      final sent = cloud.uploads.single.$2;
      expect(sent, blurLocation(spot, LocationPrivacy.approx1km));
      expect(sent, isNot(spot));
      expect(social.localPhotos.single.thumbUrl, startsWith('https://'));
      expect(social.syncProblem, isNull);
    });

    test('with the blur off, the exact spot is saved', () async {
      MapCloud.current = cloud;
      final social = SocialMapState();
      await social.setPrivacyBlur(false);
      await social.addLocalPhoto(_camera('cam:1', spot));
      await _settle();
      expect(cloud.uploads.single.$2, spot);
    });

    test('a photo taken offline waits on the phone, then uploads', () async {
      MapCloud.current = cloud;
      cloud.offline = true;
      final social = SocialMapState();
      await social.addLocalPhoto(_camera('cam:1', spot));
      await _settle();
      expect(social.localPhotos.single.thumbUrl, startsWith('data:'));
      expect(social.syncProblem, isNotNull);

      cloud.offline = false;
      await social.load();
      expect(cloud.uploads, hasLength(1));
      expect(social.localPhotos.single.thumbUrl, startsWith('https://'));
      expect(social.syncProblem, isNull);
    });

    test('deleting removes it from the account, or puts it back', () async {
      MapCloud.current = cloud;
      final social = SocialMapState();
      await social.addLocalPhoto(_camera('cam:1', spot));
      await _settle();
      final saved = social.localPhotos.single;

      cloud.offline = true;
      await social.deleteLocalPhoto(saved.id);
      expect(social.localPhotos.single.id, saved.id); // Restored.
      expect(social.syncProblem, contains("couldn't be deleted"));

      cloud.offline = false;
      await social.deleteLocalPhoto(saved.id);
      expect(social.localPhotos, isEmpty);
      expect(cloud.deleted, [saved.id]);
    });

    test("friends' shared photos load with their names", () async {
      MapCloud.current = cloud;
      cloud.friendPhotos.add(
        GalleryPhoto(
          id: 'f1',
          userId: 'friend-uuid',
          thumbUrl: 'https://example.test/f1.jpg',
          fullUrl: 'https://example.test/f1.jpg',
          lat: 11.95,
          lng: 120.22,
          takenAt: DateTime.utc(2026, 11, 30),
          country: 'PH',
        ),
      );
      final social = SocialMapState()..setFriends({'friend-uuid': 'Hana'});
      await social.load();
      expect(social.friendPhotos.single.id, 'f1');
      expect(social.nameOf('friend-uuid'), 'Hana');
      expect(social.nameOf('me'), 'You');
      expect(social.friendIds, {'friend-uuid'});
    });
  });

  group('Visited countries', () {
    test('saved to the account; offline changes are sent next time', () async {
      MapCloud.current = cloud;
      final social = SocialMapState();
      await social.load();
      await social.toggleVisited('VN');
      expect(cloud.visited, {'VN'});

      cloud.offline = true;
      await social.toggleVisited('TH');
      expect(cloud.visited, {'VN'});

      cloud.offline = false;
      await social.load();
      expect(cloud.visited, {'VN', 'TH'});
      expect(social.visitedCountries, {'VN', 'TH'});
    });

    test("the account's list wins once in step", () async {
      MapCloud.current = cloud;
      final social = SocialMapState();
      await social.load(); // First sync.
      cloud.visited = {'ID', 'MY'}; // Changed on another phone.
      await social.load();
      expect(social.visitedCountries, {'ID', 'MY'});
    });
  });

  group('Journey trail', () {
    final older = DateTime.utc(2026, 12, 1, 6);
    final newer = DateTime.utc(2026, 12, 1, 9);

    Future<void> saveOnPhone(DateTime at) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'odyssey.map.trail.v1',
        jsonEncode({
          'points': [
            [14.59, 120.97],
            [14.58, 120.98],
          ],
          'photos': <String, int>{},
          'savedAt': at.toIso8601String(),
        }),
      );
    }

    test("takes the account's trail when it is newer", () async {
      await saveOnPhone(older);
      cloud.trail = MapTrail(
        points: const [
          LatLng(10.3, 123.9),
          LatLng(10.31, 123.91),
          LatLng(10.32, 123.92),
        ],
        photos: const {'p1': 2},
        savedAt: newer,
      );
      final trail = JourneyTrailController(cloud: () => cloud);
      await trail.load();
      expect(trail.points, hasLength(3));
      expect(trail.attachedPhotos, {'p1': 2});
    });

    test("sends this phone's trail when it is newer", () async {
      await saveOnPhone(newer);
      cloud.trail = MapTrail(
        points: const [LatLng(10.3, 123.9)],
        photos: const {},
        savedAt: older,
      );
      final trail = JourneyTrailController(cloud: () => cloud);
      await trail.load();
      expect(trail.points, hasLength(2));
      expect(cloud.trail!.points, hasLength(2));
    });
  });

  test('signing out sends what is waiting, then clears this phone', () async {
    final prefs = await SharedPreferences.getInstance();
    await MapAccount.signIn(cloud);
    cloud.offline = true;
    await SocialMapState.shared.toggleVisited('KH');
    await SyncedPinRepository().save([
      const MapPin(id: '9', name: 'Angkor', point: LatLng(13.41, 103.87)),
    ]);
    cloud.offline = false;

    await MapAccount.signOut();
    expect(cloud.visited, contains('KH'));
    expect(cloud.pins.single.name, 'Angkor');
    expect(MapCloud.current, isNull);
    expect(SocialMapState.shared.visitedCountries, isEmpty);
    expect(prefs.getString(PreferencesPinRepository.storageKey), isNull);
    expect(prefs.getStringList('odyssey.map.visited.v1'), isNull);
  });
}
