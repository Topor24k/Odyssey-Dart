import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/odyssey_theme.dart';

/// Hero tag shared by the splash and the welcome header, so the logo flies
/// from the middle of the screen into place.
const logoHeroTag = 'odyssey-logo';

/// Odyssey's mark: a loop — the journey — with a dot on it: home, where
/// every odyssey ends. Drawn rather than an image, so it's sharp at any size
/// and can play its sequence: the disc lands, the route sets out from home
/// and runs the whole loop, and home pops back in as it arrives.
///
/// Give it an [animation] running 0 → 1 to play that; without one it's
/// drawn finished. Lime and ink in both light and dark mode.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 40, this.animation});

  final double size;
  final Animation<double>? animation;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          animation ?? kAlwaysCompleteAnimation,
          disc: AppColors.accent,
          ink: AppColors.onAccent,
        ),
      ),
    );
  }
}

/// The geometry, on a 100 × 100 grid. Kept in one place so the app icon
/// (android/app/src/main/res and web/icons) can be drawn to match.
abstract final class MarkGeometry {
  static const ringRadius = 24.5;
  static const ringWidth = 10.0;
  static const homeRadius = 9.0;

  /// The lime gap cut around home, so it reads as sitting on the loop.
  static const homeGap = 3.6;

  /// Home sits up and to the right: onward.
  static const homeAngle = -math.pi / 4;

  static Offset get home => Offset(
    50 + ringRadius * math.cos(homeAngle),
    50 + ringRadius * math.sin(homeAngle),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, {required this.disc, required this.ink})
    : super(repaint: t);

  final Animation<double> t;
  final Color disc;
  final Color ink;

  static const _discIn = Interval(0, 0.32, curve: Curves.easeOutBack);
  static const _route = Interval(0.16, 0.74, curve: Curves.easeInOutCubic);
  static const _homeIn = Interval(0.68, 0.92, curve: Curves.easeOutBack);
  static const _ripple = Interval(0.72, 1, curve: Curves.easeOutCubic);

  double _at(Interval i) => i.transform(t.value.clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    canvas.scale(size.width / 100);
    const centre = Offset(50, 50);
    final home = MarkGeometry.home;

    // 1. The disc lands, with a little give.
    final discScale = _at(_discIn);
    if (discScale <= 0) return;
    canvas.save();
    canvas.translate(50, 50);
    canvas.scale(discScale);
    canvas.translate(-50, -50);
    canvas.drawCircle(centre, 50, Paint()..color = disc);
    canvas.restore();
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: centre, radius: 50 * discScale)),
    );

    // 2. The route leaves home and runs the loop, a traveller at its head.
    final route = v >= 1 ? 1.0 : _at(_route);
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = MarkGeometry.ringWidth
      ..strokeCap = StrokeCap.round;
    final ring = Rect.fromCircle(
      center: centre,
      radius: MarkGeometry.ringRadius,
    );
    if (route >= 1) {
      canvas.drawCircle(centre, MarkGeometry.ringRadius, stroke);
    } else if (route > 0) {
      final sweep = route * 2 * math.pi;
      canvas.drawArc(ring, MarkGeometry.homeAngle, sweep, false, stroke);
      final head = MarkGeometry.homeAngle + sweep;
      canvas.drawCircle(
        Offset(
          50 + MarkGeometry.ringRadius * math.cos(head),
          50 + MarkGeometry.ringRadius * math.sin(head),
        ),
        MarkGeometry.ringWidth * 0.62,
        Paint()..color = ink,
      );
    }

    // 3. Home: pops in as the route arrives, with a ripple.
    final homeScale = v >= 1 ? 1.0 : _at(_homeIn);
    if (homeScale > 0) {
      canvas.drawCircle(
        home,
        (MarkGeometry.homeRadius + MarkGeometry.homeGap) * homeScale,
        Paint()..color = disc,
      );
      canvas.drawCircle(
        home,
        MarkGeometry.homeRadius * homeScale,
        Paint()..color = ink,
      );
    }
    final ripple = _at(_ripple);
    if (ripple > 0 && ripple < 1) {
      canvas.drawCircle(
        home,
        MarkGeometry.homeRadius + ripple * 16,
        Paint()
          ..color = ink.withValues(alpha: (1 - ripple) * 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * (1 - ripple) + 0.4,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.t != t || old.disc != disc || old.ink != ink;
}

/// The mark with the name beside it. With an [animation], the name wipes
/// out from behind the mark as the route closes.
class OdysseyLogo extends StatelessWidget {
  const OdysseyLogo({super.key, this.height = 40, this.animation, this.color});

  /// The mark's size; the name is scaled to match.
  final double height;
  final Animation<double>? animation;

  /// The name's colour; the page's foreground by default.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final word = Text(
      'odyssey',
      style: OdysseyType.display(
        44,
        color: color ?? AppColors.foreground,
        weight: FontWeight.w700,
        height: 1,
      ).copyWith(letterSpacing: -1.4),
    );
    // Laid out at one size and scaled, so the name keeps its proportion to
    // the mark at every height (the type scale would otherwise snap it).
    final scaled = SizedBox(
      height: height * 0.86,
      child: FittedBox(child: word),
    );
    return Semantics(
      label: 'Odyssey',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LogoMark(size: height, animation: animation),
          SizedBox(width: height * 0.26),
          // Sit the name on the mark's optical centre.
          Padding(
            padding: EdgeInsets.only(bottom: height * 0.06),
            child: animation == null
                ? scaled
                : _Wipe(animation: animation!, child: scaled),
          ),
        ],
      ),
    );
  }
}

/// Reveals its child left to right with a soft edge, sliding it out from
/// behind whatever sits to its left.
class _Wipe extends StatelessWidget {
  const _Wipe({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  static const _span = Interval(0.52, 0.94, curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final p = _span.transform(animation.value.clamp(0.0, 1.0));
        if (p >= 1) return child!;
        return Opacity(
          opacity: p <= 0 ? 0 : 1,
          child: Transform.translate(
            offset: Offset(-14 * (1 - p), 0),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => LinearGradient(
                colors: const [Colors.white, Colors.transparent],
                stops: [
                  (p * 1.2 - 0.2).clamp(0.0, 1.0),
                  (p * 1.2).clamp(0.0, 1.0),
                ],
              ).createShader(rect),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
