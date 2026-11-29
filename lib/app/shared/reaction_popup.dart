import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/motion.dart';

const _itemWidth = 68.0;
const _bubbleWidth = _itemWidth * 4 + 16;
const _bubbleHeight = 84.0;
const _gap = 8.0;

/// Shows the four reactions in a bubble that floats just above [anchor]
/// (below it when there's no room above). Choosing one calls [onChanged];
/// choosing your current reaction again clears it with null. Tapping
/// anywhere else, or Back, closes it.
Future<void> showReactionPopup(
  BuildContext anchor, {
  required Reaction? current,
  required ValueChanged<Reaction?> onChanged,
  Map<Reaction, int> counts = const {},
}) {
  final navigator = Navigator.of(anchor);
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final rect = MatrixUtils.transformRect(
    box.getTransformTo(overlay),
    Offset.zero & box.size,
  );
  HapticFeedback.selectionClick();
  return navigator.push(
    _ReactionRoute(
      anchor: rect,
      current: current,
      counts: counts,
      onChanged: onChanged,
      reduced: AppMotion.reduced(anchor),
      barrierLabel: MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
    ),
  );
}

class _ReactionRoute extends PopupRoute<void> {
  _ReactionRoute({
    required this.anchor,
    required this.current,
    required this.counts,
    required this.onChanged,
    required this.reduced,
    required this.barrierLabel,
  });

  final Rect anchor;
  final Reaction? current;
  final Map<Reaction, int> counts;
  final ValueChanged<Reaction?> onChanged;
  final bool reduced;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => const Color(0x1A000000);

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: reduced ? 120 : 520);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 140);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final above = anchor.top - _bubbleHeight - _gap >= padding.top + _gap;
    final double left = (anchor.left - 4).clamp(
      16.0,
      math.max(16.0, size.width - _bubbleWidth - 16),
    );
    final top = above
        ? anchor.top - _bubbleHeight - _gap
        : anchor.bottom + _gap;
    // Grow out of the button that opened it.
    final originX = ((anchor.center.dx - left) / _bubbleWidth) * 2 - 1;
    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: _bubbleWidth,
          height: _bubbleHeight,
          child: _Bubble(
            route: this,
            animation: animation,
            origin: Alignment(originX.clamp(-1.0, 1.0), above ? 1 : -1),
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.route,
    required this.animation,
    required this.origin,
  });

  final _ReactionRoute route;
  final Animation<double> animation;
  final Alignment origin;

  @override
  Widget build(BuildContext context) {
    final bubble = Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'Reactions',
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.hero),
            border: AppColors.isDark
                ? Border.all(color: AppColors.border)
                : null,
            boxShadow: AppShadow.e2,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                for (final (i, r) in Reaction.values.indexed)
                  _Item(
                    reaction: r,
                    count: route.counts[r] ?? 0,
                    selected: r == route.current,
                    index: i,
                    animation: animation,
                    reduced: route.reduced,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      route.onChanged(r == route.current ? null : r);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.35),
    );
    if (route.reduced) return FadeTransition(opacity: fade, child: bubble);
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        alignment: origin,
        scale: Tween(begin: 0.55, end: 1.0).animate(
          CurvedAnimation(
            parent: animation,
            curve: const Interval(0, 0.7, curve: Curves.easeOutBack),
            reverseCurve: Curves.easeIn,
          ),
        ),
        child: bubble,
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.reaction,
    required this.count,
    required this.selected,
    required this.index,
    required this.animation,
    required this.reduced,
    required this.onTap,
  });

  final Reaction reaction;
  final int count;
  final bool selected;
  final int index;
  final Animation<double> animation;
  final bool reduced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = Semantics(
      button: true,
      selected: selected,
      label: '${reaction.label}, $count',
      hint: selected ? 'Removes your reaction' : null,
      excludeSemantics: true,
      child: Press(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: SizedBox(
            width: _itemWidth,
            height: _bubbleHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: AppMotion.enter,
                  curve: AppMotion.ease,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.accent : AppColors.surface2,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    reaction.icon,
                    size: 22,
                    color: selected ? AppColors.onAccent : AppColors.foreground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  reaction.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: OdysseyType.sans(
                    12,
                    color: selected ? AppColors.foreground : AppColors.body,
                    weight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (reduced) return item;
    // Each reaction pops in a beat after the one before.
    final start = 0.12 + index * 0.08;
    return ScaleTransition(
      scale: Tween(begin: 0.3, end: 1.0).animate(
        CurvedAnimation(
          parent: animation,
          curve: Interval(start, start + 0.5, curve: Curves.easeOutBack),
          reverseCurve: Curves.easeIn,
        ),
      ),
      child: item,
    );
  }
}
