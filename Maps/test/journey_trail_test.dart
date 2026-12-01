import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:odyssey_map/odyssey_map.dart';

class TrackLocation extends MapLocation {
  TrackLocation({this.denied = false});
  final bool denied;
  final changes = StreamController<LatLng>.broadcast();
  @override
  Future<LatLng?> current({bool requestPermission = true}) async =>
      denied ? null : const LatLng(14.59, 120.973);
  @override
  Stream<LatLng> watch() => changes.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'foreground trail and attached photo persist locally after stopping',
    () async {
      final location = TrackLocation();
      final trail = JourneyTrailController(location: location);
      await trail.start();
      expect(trail.recording, isTrue);
      location.changes.add(const LatLng(14.591, 120.973));
      await Future<void>.delayed(Duration.zero);
      await trail.attachPhoto(
        GalleryPhoto(
          id: 'photo',
          userId: 'user',
          thumbUrl: '',
          fullUrl: '',
          lat: 14.591,
          lng: 120.973,
          takenAt: DateTime(2026, 12, 1),
          country: 'PH',
        ),
      );
      await trail.stop();
      expect(trail.recording, isFalse);
      final restored = JourneyTrailController(location: location);
      await restored.load();
      expect(restored.points.length, 2);
      expect(restored.attachedPhotos['photo'], 1);
      trail.dispose();
      restored.dispose();
      await location.changes.close();
    },
  );
  test('denied GPS leaves recording off with actionable fallback', () async {
    final location = TrackLocation(denied: true);
    final trail = JourneyTrailController(location: location);
    await trail.start();
    expect(trail.recording, isFalse);
    expect(trail.error, contains('permission'));
    trail.dispose();
    await location.changes.close();
  });
}
