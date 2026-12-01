import 'dart:ui' show Size;

/// One visible tile grid plus 25% headroom; bounded independently of pack size.
int offlineRasterBudget(Size viewport, double pixelRatio) {
  final columns = (viewport.width / 256).ceil() + 1;
  final rows = (viewport.height / 256).ceil() + 1;
  final tileBytes = 256 * 256 * pixelRatio * pixelRatio * 4;
  return (columns * rows * tileBytes * 1.25).ceil().clamp(
    32 * 1024 * 1024,
    192 * 1024 * 1024,
  );
}
