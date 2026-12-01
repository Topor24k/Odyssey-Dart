import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../routing/routing_provider.dart';

enum DrawGeometryKind { polyline, polygon }

class DrawnGeometry {
  const DrawnGeometry({
    required this.id,
    required this.kind,
    required this.points,
  });
  final String id;
  final DrawGeometryKind kind;
  final List<LatLng> points;

  double get lengthMetres {
    if (points.length < 2) return 0;
    var sum = 0.0;
    for (var i = 1; i < points.length; i++) {
      sum += haversineMetres(points[i - 1], points[i]);
    }
    if (kind == DrawGeometryKind.polygon && points.length >= 3) {
      sum += haversineMetres(points.last, points.first);
    }
    return sum;
  }

  /// Spherical excess / projected geodesic area in square metres (WGS84 mean R).
  double get areaSqMetres {
    if (kind != DrawGeometryKind.polygon || points.length < 3) return 0;
    const earthRadius = 6371008.8;
    const toRad = math.pi / 180;
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      final p1 = points[i];
      final p2 = points[(i + 1) % points.length];
      final lon1 = p1.longitude * toRad;
      final lon2 = p2.longitude * toRad;
      final lat1 = p1.latitude * toRad;
      final lat2 = p2.latitude * toRad;
      sum += (lon2 - lon1) * (2 + math.sin(lat1) + math.sin(lat2));
    }
    return (sum.abs() * earthRadius * earthRadius / 2);
  }
}

class MapDrawingController extends ChangeNotifier {
  bool drawing = false;
  bool panMode = false;
  DrawGeometryKind kind = DrawGeometryKind.polyline;
  final List<LatLng> _draft = <LatLng>[];
  final List<DrawnGeometry> _shapes = <DrawnGeometry>[];

  List<LatLng> get draft => List.unmodifiable(_draft);
  List<DrawnGeometry> get shapes => List.unmodifiable(_shapes);

  DrawnGeometry? get activeDraft => _draft.isEmpty
      ? null
      : DrawnGeometry(id: 'draft', kind: kind, points: List.unmodifiable(_draft));

  void enablePan() {
    panMode = true;
    drawing = false;
    notifyListeners();
  }

  void togglePan() {
    panMode = !panMode;
    if (panMode) drawing = false;
    notifyListeners();
  }

  void toggleDrawing() {
    drawing = !drawing;
    if (drawing) panMode = false;
    notifyListeners();
  }

  void setKind(DrawGeometryKind value) {
    if (kind == value) return;
    kind = value;
    notifyListeners();
  }

  bool consumeTap(LatLng point) {
    if (!drawing) return false;
    _draft.add(point);
    notifyListeners();
    return true;
  }

  void undo() {
    if (_draft.isNotEmpty) {
      _draft.removeLast();
      notifyListeners();
    }
  }

  void finish() {
    final minPoints = kind == DrawGeometryKind.polygon ? 3 : 2;
    if (_draft.length >= minPoints) {
      _shapes.add(
        DrawnGeometry(
          id: 'geo:${DateTime.now().microsecondsSinceEpoch}',
          kind: kind,
          points: List.unmodifiable(_draft),
        ),
      );
      _draft.clear();
    }
    drawing = false;
    notifyListeners();
  }

  void clearAll() {
    _draft.clear();
    _shapes.clear();
    notifyListeners();
  }
}

String formatDistance(double metres) => metres >= 1000
    ? '${(metres / 1000).toStringAsFixed(2)} km'
    : '${metres.round()} m';

String formatArea(double sqMetres) {
  if (sqMetres >= 1e6) return '${(sqMetres / 1e6).toStringAsFixed(2)} km²';
  if (sqMetres >= 1e4) return '${(sqMetres / 1e4).toStringAsFixed(2)} ha';
  return '${sqMetres.round()} m²';
}
