import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'odyssey_theme.dart';

/// Remembers light or dark on this phone. With no choice yet, follows the
/// phone's own setting.
abstract final class ThemePrefs {
  static const _key = 'appearance.dark';

  static Future<bool> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_key);
      if (saved != null) return saved;
    } on Exception catch (e) {
      debugPrint('Theme preference unavailable: $e');
    }
    return ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark;
  }

  static Future<void> save(bool dark) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, dark);
    } on Exception catch (e) {
      debugPrint('Could not save theme preference: $e');
    }
  }
}

/// Hosts the whole app and switches between light and dark. The new theme
/// spreads out in a circle from the switch that was tapped, so it's clear
/// what changed and where it came from.
class ThemeHost extends StatefulWidget {
  const ThemeHost({super.key, required this.builder});

  final WidgetBuilder builder;

  static ThemeHostState of(BuildContext context) =>
      context.findAncestorStateOfType<ThemeHostState>()!;

  @override
  State<ThemeHost> createState() => ThemeHostState();
}

class ThemeHostState extends State<ThemeHost>
    with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  ui.Image? _snapshot;
  Offset _origin = Offset.zero;
  bool _busy = false;

  bool get dark => AppColors.isDark;

  @override
  void dispose() {
    _reveal.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  /// Switches theme. [from] is where the switch is on screen, in global
  /// coordinates; the new theme grows from there.
  Future<void> setDark(bool value, {Offset? from}) async {
    if (value == dark || _busy) return;
    _busy = true;
    final view = View.of(context);
    final reduce =
        view.platformDispatcher.accessibilityFeatures.disableAnimations;
    ui.Image? shot;
    if (!reduce) {
      try {
        final box =
            _boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        shot = await box.toImage(pixelRatio: view.devicePixelRatio);
      } on Object catch (e) {
        debugPrint('Theme snapshot unavailable: $e');
      }
    }
    if (!mounted) return;
    AppColors.use(value ? darkPalette : lightPalette);
    ThemePrefs.save(value);
    setState(() {
      _snapshot = shot;
      _origin =
          from ??
          Offset(view.physicalSize.width / view.devicePixelRatio / 2, 0);
    });
    // Colours are read straight from the tokens, so every widget redraws.
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    _reveal.duration = Duration(milliseconds: shot == null ? 150 : 480);
    await _reveal.forward(from: 0);
    if (!mounted) return;
    setState(() => _snapshot = null);
    shot?.dispose();
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(key: _boundary, child: widget.builder(context)),
          if (_snapshot != null)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _reveal,
                builder: (context, _) {
                  final view = View.of(context);
                  final size = view.physicalSize / view.devicePixelRatio;
                  final far = math.sqrt(
                    math.pow(math.max(_origin.dx, size.width - _origin.dx), 2) +
                        math.pow(
                          math.max(_origin.dy, size.height - _origin.dy),
                          2,
                        ),
                  );
                  final t = AppMotion.ease.transform(_reveal.value);
                  return ClipPath(
                    clipper: _OutsideCircle(_origin, far * t),
                    child: RawImage(image: _snapshot, fit: BoxFit.fill),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Everything except a circle: the old theme, with a hole the new one
/// shows through.
class _OutsideCircle extends CustomClipper<Path> {
  _OutsideCircle(this.center, this.radius);

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_OutsideCircle old) =>
      old.radius != radius || old.center != center;
}
