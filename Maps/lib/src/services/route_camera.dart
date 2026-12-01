import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

EdgeInsets routeFitPadding(MapController map) {
  final size = map.camera.nonRotatedSize;
  return EdgeInsets.fromLTRB(
    size.width >= 800 ? 360 : 24,
    (size.height * .18).clamp(24, 180),
    (size.width * .08).clamp(16, 80),
    (size.height * .2).clamp(24, 180),
  );
}
