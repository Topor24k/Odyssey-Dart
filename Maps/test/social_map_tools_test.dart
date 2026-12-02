import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/tiny_assets.dart';
import 'support/widget_pumps.dart';
import 'support/workspace_assets.dart';

const _tinyPngDataUrl =
    'data:image/png;base64,'
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

class _FakeLocation extends MapLocation {
  _FakeLocation(this.point);
  final LatLng? point;
  @override
  Future<LatLng?> current({bool requestPermission = true}) async => point;
  @override
  Stream<LatLng> watch() => const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('SocialMapState tracks visited countries, privacy blur, share URLs and trail share', () async {
    final social = SocialMapState(persist: false);
    expect(social.privacyBlurEnabled, isTrue);
    expect(social.visitedCount, 0);
    expect(social.totalCountries, 11);

    await social.toggleVisited('PH');
    await social.toggleVisited('SG');
    expect(social.visitedCount, 2);

    const exact = LatLng(7.07314, 125.61284);
    final blurredUrl = social.shareLocationUrl(exact, label: 'Davao');
    expect(blurredUrl, contains('privacy=approx1km'));
    expect(blurredUrl, isNot(contains('7.07314')));

    await social.setPrivacyBlur(false);
    final exactUrl = social.shareLocationUrl(exact, label: 'Davao');
    expect(exactUrl, contains('privacy=exact'));
    expect(exactUrl, contains('7.07314'));

    final summary = social.buildTrailShareText(
      const [LatLng(7.0731, 125.6128), LatLng(7.0831, 125.6228)],
      2,
    );
    expect(summary, contains('Odyssey Journey Trail'));
    expect(summary, contains('2 attached photos'));
    expect(detectSeaCountry(const LatLng(14.5995, 120.9842)), 'PH');
    expect(detectSeaCountry(const LatLng(1.3521, 103.8198)), 'SG');
    social.dispose();
  });

  test('MapDrawingController computes polyline length and polygon geodesic area', () {
    final drawing = MapDrawingController();
    drawing.toggleDrawing();
    expect(drawing.drawing, isTrue);
    drawing.setKind(DrawGeometryKind.polygon);
    drawing.consumeTap(const LatLng(7.070, 125.610));
    drawing.consumeTap(const LatLng(7.070, 125.620));
    drawing.consumeTap(const LatLng(7.080, 125.620));
    drawing.consumeTap(const LatLng(7.080, 125.610));
    expect(drawing.activeDraft!.areaSqMetres, greaterThan(1e6));
    expect(drawing.activeDraft!.lengthMetres, greaterThan(4000));
    drawing.finish();
    expect(drawing.shapes.length, 1);
    expect(drawing.drawing, isFalse);
    drawing.dispose();
  });

  testWidgets('MapGalleryPage offers GPS choice, pins via GPS, and supports deleting uploaded photo', (
    tester,
  ) async {
    final social = SocialMapState(persist: false);
    await tester.pumpWidget(
      MaterialApp(
        home: MapGalleryPage(
          repository: const MockGalleryPhotoRepository(),
          social: social,
          location: _FakeLocation(const LatLng(7.0731, 125.6128)),
          initialCenter: const LatLng(7.0731, 125.6128),
          initialZoom: 12,
          capturePhoto: () async => _tinyPngDataUrl,
        ),
      ),
    );
    await tester.pump();
    expect(find.byTooltip('Zoom in'), findsOneWidget);
    expect(find.byTooltip('Zoom out'), findsOneWidget);
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(find.text('Use my current GPS location'), findsOneWidget);
    expect(find.text('Pick location on map'), findsOneWidget);

    await tester.tap(find.text('Use my current GPS location'));
    await tester.pumpAndSettle();
    expect(social.localPhotos.length, 1);

    await social.deleteLocalPhoto(social.localPhotos.first.id);
    expect(social.localPhotos, isEmpty);
    social.dispose();
  });

  testWidgets('Tools holds trail, measuring and sharing; measuring closes it', (
    tester,
  ) async {
    HttpOverrides.global = NoNetwork();
    addTearDown(() => HttpOverrides.global = null);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OdysseyMapScreen(
            assetBundle: WorkspaceAssets(),
            pinRepository: MemoryPins(),
          ),
        ),
      ),
    );
    await showMapActions(tester);
    await untilVisible(tester, find.text('Tools'));
    // Pan and draw no longer crowd the map's edge.
    expect(find.byTooltip('Pan map without dropping pins'), findsNothing);
    expect(find.byTooltip('Draw line or polygon geometry'), findsNothing);

    await tester.tap(find.text('Tools'));
    await advanceMap(tester);
    expect(find.text('Privacy blur (~1 km)'), findsOneWidget);
    expect(find.text('Start trail'), findsOneWidget);

    // Measuring closes Tools (no overlap) and shows the drawing tools.
    await tester.tap(find.text('Measure'));
    await advanceMap(tester);
    expect(find.text('Line'), findsOneWidget);
    expect(find.text('Privacy blur (~1 km)'), findsNothing);

    // Opening Tools again stops measuring.
    await tester.tap(find.text('Tools'));
    await advanceMap(tester);
    expect(find.text('Line'), findsNothing);
    expect(find.text('Share location / QR'), findsOneWidget);

    await tester.ensureVisible(find.text('Share location / QR'));
    await tester.tap(find.text('Share location / QR'));
    await advanceMap(tester);
    expect(find.text('Share Location Link & QR'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
