import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../services/journey_trail.dart';
import 'gallery_image.dart';
import 'gallery_photo.dart';
import 'photo_viewer.dart';

class PhotoMarkers extends StatelessWidget {
  const PhotoMarkers({
    super.key,
    required this.photos,
    required this.privacy,
    required this.controller,
    this.journey,
    this.onDeletePhoto,
  });
  final List<GalleryPhoto> photos;
  final LocationPrivacy privacy;
  final MapController controller;
  final JourneyTrailController? journey;
  final Future<void> Function(GalleryPhoto photo)? onDeletePhoto;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final visible = photos
        .where((p) => camera.visibleBounds.contains(p.displayPoint(privacy)))
        .toList();
    return MarkerLayer(
      markers: [
        for (final c in clusterPhotos(visible, camera.zoom, privacy))
          Marker(
            point: c.point,
            width: 72,
            height: 82,
            alignment: Alignment.topCenter,
            child: Semantics(
              label: c.photos.length > 1
                  ? '${c.photos.length} photos'
                  : 'Open photo',
              button: true,
              child: GestureDetector(
                onTap: () {
                  if (c.photos.length > 1 && camera.zoom < 16) {
                    controller.move(c.point, (camera.zoom + 2).clamp(3, 16));
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PhotoViewer(
                        photos: c.photos,
                        journey: journey,
                        onDeletePhoto: onDeletePhoto,
                      ),
                    ),
                  );
                },
                child: _PhotoBubblePin(
                  thumbUrl: c.photos.first.thumbUrl,
                  count: c.photos.length,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Apple-Photos-style rounded photo pin with white border, bottom-left cluster
/// count overlay, and downward pointer anchored on the exact map coordinate.
class _PhotoBubblePin extends StatelessWidget {
  const _PhotoBubblePin({required this.thumbUrl, required this.count});
  final String thumbUrl;
  final int count;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x44000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: cs.surfaceContainerHighest,
                  child: GalleryImage(
                    thumbUrl,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    cacheWidth: 140,
                  ),
                ),
                if (count > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(6, 10, 6, 3),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0xB3000000)],
                        ),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        CustomPaint(
          size: const Size(14, 8),
          painter: const _PointerTrianglePainter(),
        ),
      ],
    );
  }
}

class _PointerTrianglePainter extends CustomPainter {
  const _PointerTrianglePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PointerTrianglePainter old) => false;
}
