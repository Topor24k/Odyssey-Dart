import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:odyssey_map/src/gallery/gallery_filters.dart';
import 'package:odyssey_map/src/gallery/photo_markers.dart';
import 'support/tiny_assets.dart';
import 'package:odyssey_map/src/widgets/route_summary.dart';
import 'support/widget_pumps.dart';

class NoLocation extends MapLocation {
  @override
  Future<LatLng?> current({bool requestPermission = true}) async => null;
  @override
  Stream<LatLng> watch() => const Stream.empty();
}

class FixedLocation extends NoLocation {
  @override
  Future<LatLng?> current({bool requestPermission = true}) async =>
      const LatLng(10, 106);
}

class CountingProvider extends RoutingProvider {
  int calls = 0;
  @override
  Future<RouteResult> route(LatLng a, LatLng b, TravelMode mode) async {
    calls++;
    return RouteResult(
      [a, LatLng(a.latitude, b.longitude), b],
      2200,
      400,
      const [],
      0,
      0,
      mode: mode,
      source: 'api',
    );
  }
}

GalleryPhoto photo(String id, String country, double lat, double lng) =>
    GalleryPhoto(
      id: id,
      userId: id,
      thumbUrl: '',
      fullUrl: '',
      lat: lat,
      lng: lng,
      takenAt: DateTime(2026, 11, 20),
      country: country,
    );
void main() {
  final photos = [
    photo('one', 'PH', 14.5901, 120.9731),
    photo('two', 'PH', 14.59012, 120.97312),
    photo('three', 'VN', 10.8, 106.7),
  ];
  test('photo clusters and rendered location blur preserve privacy', () {
    final p = const LatLng(14.590123, 120.973456);
    expect(blurLocation(p, LocationPrivacy.exact), p);
    final blurred = blurLocation(p, LocationPrivacy.approx1km);
    expect(blurred, isNot(p));
    expect(haversineMetres(p, blurred), lessThan(800));
    expect(
      clusterPhotos(
        photos,
        5,
        LocationPrivacy.approx1km,
      ).map((c) => c.photos.length),
      contains(2),
    );
    expect(filterPhotos(photos, country: 'VN').single.id, 'three');
    expect(filterPhotos(photos, user: 'two').single.id, 'two');
  });
  testWidgets('Gallery country filter changes only photo markers', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapGalleryPage(repository: MockGalleryPhotoRepository(photos)),
      ),
    );
    await advanceMap(tester);
    expect(
      tester.widget<PhotoMarkers>(find.byType(PhotoMarkers)).photos.length,
      3,
    );
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Vietnam'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    final vietnam = find.text('Vietnam').last;
    await tester.tap(vietnam);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PhotoMarkers>(find.byType(PhotoMarkers))
          .photos
          .single
          .country,
      'VN',
    );
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('GetDirectionsButton prefills To even when GPS is denied', (
    tester,
  ) async {
    const to = LatLng(10, 106);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GetDirectionsButton(
            to,
            label: 'Story destination',
            location: NoLocation(),
            assetBundle: TinyAssets(),
            pinRepository: MemoryPins(),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Get directions'));
    await advanceMap(tester);
    await untilVisible(tester, find.text('Story destination'));
    expect(find.text('Choose starting point'), findsOneWidget);
    expect(find.text('Story destination'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('story tap uses GPS and requests a road route only after tap', (
    tester,
  ) async {
    final provider = CountingProvider();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GetDirectionsButton(
            const LatLng(10.01, 106.01),
            label: 'Road destination',
            location: FixedLocation(),
            assetBundle: TinyAssets(),
            pinRepository: MemoryPins(),
            routingProvider: provider,
          ),
        ),
      ),
    );
    expect(provider.calls, 0);
    await tester.tap(find.text('Get directions'));
    await advanceMap(tester);
    await untilVisible(tester, find.byType(RouteSummary));
    expect(provider.calls, 1);
    expect(find.text('Your location'), findsOneWidget);
    expect(
      tester
          .widget<RouteSummary>(find.byType(RouteSummary))
          .route
          .points
          .length,
      3,
    );
    expect(
      tester
          .widget<RouteSummary>(find.byType(RouteSummary))
          .route
          .isStraightLine,
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
