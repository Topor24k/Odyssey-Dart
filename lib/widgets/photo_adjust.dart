import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../data/photo_safety.dart';
import '../theme/odyssey_theme.dart';
import 'photo.dart';
import 'ui.dart';

/// Lets you drag and pinch a freshly picked photo inside a frame — a circle
/// for a profile photo, a wide strip for a cover — and returns just what's
/// in the frame. Null if you cancel.
Future<Photo?> adjustPhoto(
  BuildContext context,
  Photo picked, {
  bool circle = true,
  double aspect = 1,
  int outputWidth = 800,
}) async {
  final bytes = picked.bytes;
  if (bytes == null) return picked;
  return Navigator.of(context).push<Photo>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _AdjustScreen(
        bytes: bytes,
        circle: circle,
        aspect: aspect,
        outputWidth: outputWidth,
      ),
    ),
  );
}

class _AdjustScreen extends StatefulWidget {
  const _AdjustScreen({
    required this.bytes,
    required this.circle,
    required this.aspect,
    required this.outputWidth,
  });

  final Uint8List bytes;
  final bool circle;
  final double aspect;
  final int outputWidth;

  @override
  State<_AdjustScreen> createState() => _AdjustScreenState();
}

class _AdjustScreenState extends State<_AdjustScreen> {
  final _view = TransformationController();

  /// The photo turned upright and with its hidden details removed, so what
  /// you see here is exactly what gets cropped.
  Uint8List? _upright;
  Size? _pixels;
  Size? _laidOut;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    try {
      final upright = await cleanPhoto(widget.bytes);
      final decoded = await decodeImageFromList(upright);
      if (!mounted) return;
      setState(() {
        _upright = upright;
        _pixels = Size(decoded.width.toDouble(), decoded.height.toDouble());
      });
      decoded.dispose();
    } on Object {
      if (mounted) setState(() => _error = 'That photo couldn\'t be opened.');
    }
  }

  Size _frame(Size view) {
    final w = widget.circle
        ? (view.width - 48).clamp(200.0, 380.0)
        : view.width - 32;
    return Size(w, widget.circle ? w : w / widget.aspect);
  }

  /// Fits the photo to cover the frame, centred.
  void _reset(Size view) {
    final frame = _frame(view);
    final px = _pixels!;
    final s = [
      frame.width / px.width,
      frame.height / px.height,
    ].reduce((a, b) => a > b ? a : b);
    final child = Size(px.width * s, px.height * s);
    _laidOut = child;
    _view.value = Matrix4.identity()
      ..translateByDouble(
        (view.width - child.width) / 2,
        (view.height - child.height) / 2,
        0,
        1,
      );
  }

  Future<void> _use(Size view) async {
    final px = _pixels!;
    final child = _laidOut!;
    final frame = _frame(view);
    final frameRect = Rect.fromCenter(
      center: view.center(Offset.zero),
      width: frame.width,
      height: frame.height,
    );
    // The frame, in the photo's own pixels.
    final inverse = Matrix4.inverted(_view.value);
    final tl = MatrixUtils.transformPoint(inverse, frameRect.topLeft);
    final br = MatrixUtils.transformPoint(inverse, frameRect.bottomRight);
    final k = px.width / child.width;
    final crop = Rect.fromLTRB(
      tl.dx * k,
      tl.dy * k,
      br.dx * k,
      br.dy * k,
    ).intersect(Offset.zero & px);
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final out = await compute(_crop, (
      _upright!,
      crop.left.round(),
      crop.top.round(),
      crop.width.round(),
      crop.height.round(),
      widget.outputWidth,
    ));
    if (mounted) Navigator.of(context).pop(Photo.picked(out));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, box) {
          final view = box.biggest;
          if (_error != null) {
            return Center(
              child: Text(
                _error!,
                style: OdysseyType.sans(15, color: Colors.white),
              ),
            );
          }
          if (_upright == null) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }
          if (_laidOut == null) {
            // Fit the photo once the screen's size is known.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _laidOut == null) setState(() => _reset(view));
            });
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }
          final frame = _frame(view);
          return Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  transformationController: _view,
                  constrained: false,
                  minScale: 1,
                  maxScale: 6,
                  boundaryMargin: EdgeInsets.symmetric(
                    horizontal: (view.width - frame.width) / 2,
                    vertical: (view.height - frame.height) / 2,
                  ),
                  child: SizedBox(
                    width: _laidOut!.width,
                    height: _laidOut!.height,
                    child: Image.memory(
                      _upright!,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
              // Darken everything outside the frame.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _Mask(frame: frame, circle: widget.circle),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: MediaQuery.paddingOf(context).top + 18,
                child: Column(
                  children: [
                    Text(
                      widget.circle ? 'Adjust your photo' : 'Adjust your cover',
                      style: OdysseyType.display(
                        24,
                        color: Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Drag to move, pinch to zoom',
                      style: OdysseyType.sans(15, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: MediaQuery.paddingOf(context).bottom + 20,
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Cancel',
                        kind: ButtonKind.secondary,
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        label: 'Use photo',
                        loading: _saving,
                        onPressed: () => _use(view),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 12,
                top: MediaQuery.paddingOf(context).top + 8,
                child: IconButton(
                  tooltip: 'Reset',
                  onPressed: () => setState(() => _reset(view)),
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Mask extends CustomPainter {
  _Mask({required this.frame, required this.circle});

  final Size frame;
  final bool circle;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: frame.width,
      height: frame.height,
    );
    final hole = circle
        ? (Path()..addOval(rect))
        : (Path()..addRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(20)),
          ));
    final shade = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      hole,
    );
    canvas.drawPath(
      shade,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    canvas.drawPath(
      hole,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Mask old) => old.frame != frame || old.circle != circle;
}

/// Cuts the frame out of the upright photo and saves it as a JPEG no wider
/// than [width] pixels. Runs off the main thread.
Uint8List _crop((Uint8List, int, int, int, int, int) job) {
  final (bytes, x, y, w, h, width) = job;
  var photo = img.decodeImage(bytes)!;
  photo = img.copyCrop(
    photo,
    x: x,
    y: y,
    width: w.clamp(1, photo.width),
    height: h.clamp(1, photo.height),
  );
  if (photo.width > width) photo = img.copyResize(photo, width: width);
  return img.encodeJpg(photo, quality: 88);
}
