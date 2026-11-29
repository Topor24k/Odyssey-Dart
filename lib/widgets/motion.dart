import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../theme/odyssey_theme.dart';

/// Fades and lifts its child in the first time it appears, staggered by
/// [index] so lists settle in one after another.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _step = 55;
  static const _length = 460;

  late final int _delay = math.min(widget.index, 8) * _step;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _length + _delay),
  )..forward();
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(_delay / (_length + _delay), 1, curve: Curves.easeOutCubic),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Respect the phone's "reduce motion" setting.
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    // FadeTransition fades in the compositor; only the small lift rebuilds.
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1 - _curve.value) * 18),
          child: child,
        ),
      ),
    );
  }
}

/// Gives its child a springy bounce whenever [trigger] changes, e.g. a heart
/// when it's liked.
class Pop extends StatefulWidget {
  const Pop({super.key, required this.trigger, required this.child});

  final Object? trigger;
  final Widget child;

  @override
  State<Pop> createState() => _PopState();
}

class _PopState extends State<Pop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _scale = TweenSequence([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.35,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.35,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.elasticOut)),
      weight: 65,
    ),
  ]).animate(_controller);

  @override
  void didUpdateWidget(Pop old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}

/// Everything tappable: sinks to 96% under a finger and springs back with
/// a slight overshoot when released.
class Press extends StatefulWidget {
  const Press({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down() {
    if (!widget.enabled || AppMotion.reduced(context)) return;
    _c.animateTo(0.96, duration: AppMotion.micro, curve: Curves.easeOut);
  }

  void _up() {
    if (!widget.enabled) return;
    _c.animateWith(SpringSimulation(AppMotion.press, _c.value, 1, 0));
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) =>
            Transform.scale(scale: _c.value, child: child),
        child: widget.child,
      ),
    );
  }
}

/// A page that slides in from the edge and can be swiped back from it.
/// Shared [Hero] elements travel between the two screens.
Route<T> softRoute<T>(WidgetBuilder builder) =>
    CupertinoPageRoute<T>(builder: builder);
