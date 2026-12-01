import 'dart:math' as math;
import 'dart:ui' show Offset;
import 'package:flutter_map/flutter_map.dart';
import '../models/sea_region.dart';

/// Keeps the complete viewport inside the region, including on wide screens.
/// Raises the effective minimum zoom when needed to prevent blank edges.
class SeaCameraConstraint extends CameraConstraint {
  const SeaCameraConstraint();

  @override
  MapCamera? constrain(MapCamera camera) {
    final size = camera.nonRotatedSize;
    if (size.width <= 0 || size.height <= 0) return camera;
    final northEast = camera.projectAtZoom(odysseySeaBounds.northEast);
    final southWest = camera.projectAtZoom(odysseySeaBounds.southWest);
    final visible = camera.pixelBounds;
    if (visible.left >= southWest.dx &&
        visible.right <= northEast.dx &&
        visible.top >= northEast.dy &&
        visible.bottom <= southWest.dy) {
      return camera;
    }
    final ratio = math.max(
      (size.width + 2) / (northEast.dx - southWest.dx).abs(),
      (size.height + 2) / (southWest.dy - northEast.dy).abs(),
    );
    final fitted = ratio > 1
        ? camera.withPosition(
            zoom: camera.zoom + math.log(ratio) / math.ln2 + 0.00001,
          )
        : camera;
    // MapCamera floors its pixel center. Leave one pixel on every edge so
    // that rounding cannot expose territory outside the navigation rectangle.
    final ne = fitted.projectAtZoom(odysseySeaBounds.northEast);
    final sw = fitted.projectAtZoom(odysseySeaBounds.southWest);
    final center = fitted.projectAtZoom(fitted.center);
    final halfWidth = size.width / 2 + 1;
    final halfHeight = size.height / 2 + 1;
    return fitted.withPosition(
      center: fitted.unprojectAtZoom(
        Offset(
          center.dx.clamp(sw.dx + halfWidth, ne.dx - halfWidth),
          center.dy.clamp(ne.dy + halfHeight, sw.dy - halfHeight),
        ),
      ),
    );
  }
}
