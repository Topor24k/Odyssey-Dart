import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../theme/odyssey_theme.dart';
import 'kit.dart';
import 'motion.dart';

// Buttons ──────────────────────────────────────────────────────────────────

enum ButtonKind { primary, secondary, ink, ghost }

/// A full-round button. Primary is lime with ink text — the one main action
/// on a screen. When it can't be used, it says why in [disabledLabel].
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = ButtonKind.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.disabledLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final String? disabledLabel;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null && !loading;
    final (bg, fg, side) = !on && !loading
        ? (AppColors.surface2, AppColors.muted, BorderSide.none)
        : switch (kind) {
            ButtonKind.primary => (
              AppColors.accent,
              AppColors.onAccent,
              BorderSide.none,
            ),
            ButtonKind.ink => (
              AppColors.inkCard,
              AppColors.onInkCard,
              BorderSide.none,
            ),
            ButtonKind.secondary => (
              AppColors.surface,
              AppColors.foreground,
              BorderSide(color: AppColors.input),
            ),
            ButtonKind.ghost => (
              Colors.transparent,
              AppColors.foreground,
              BorderSide.none,
            ),
          };
    final text = on || loading ? label : (disabledLabel ?? label);
    return Semantics(
      button: true,
      enabled: on,
      label: text,
      excludeSemantics: true,
      child: Press(
        enabled: on,
        child: Material(
          color: bg,
          shape: StadiumBorder(side: side),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: on ? onPressed : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: 52,
                minWidth: expand ? double.infinity : 52,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (loading)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: fg,
                        ),
                      )
                    else ...[
                      if (icon != null && on) ...[
                        Icon(icon, size: 20, color: fg),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          text,
                          textAlign: TextAlign.center,
                          style: OdysseyType.sans(
                            15,
                            color: fg,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Circle actions ───────────────────────────────────────────────────────────

/// A 56px round action with its label underneath. The touch floods the
/// circle with lime from where the finger landed. [filled] makes it lime.
class IconCircle extends StatefulWidget {
  const IconCircle({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  State<IconCircle> createState() => _IconCircleState();
}

class _IconCircleState extends State<IconCircle>
    with SingleTickerProviderStateMixin {
  late final _flood = AnimationController(
    vsync: this,
    duration: AppMotion.enter,
  );
  Offset _at = const Offset(28, 28);

  @override
  void dispose() {
    _flood.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.filled ? AppColors.accent : AppColors.surface;
    final fg = widget.filled ? AppColors.onAccent : AppColors.foreground;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) {
          _at = d.localPosition;
          if (!AppMotion.reduced(context)) _flood.forward(from: 0);
        },
        onTapCancel: () => _flood.reverse(),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
          _flood.reverse();
        },
        child: Press(
          child: SizedBox(
            width: 68,
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: bg,
                    shape: BoxShape.circle,
                    boxShadow: widget.filled ? null : AppShadow.e1,
                  ),
                  child: ClipOval(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _flood,
                          builder: (context, _) => CustomPaint(
                            size: const Size(56, 56),
                            painter: _FloodPainter(
                              center: _at - const Offset(6, 0),
                              t: _flood.value,
                              color: widget.filled
                                  ? AppColors.accentStrong
                                  : AppColors.accent,
                            ),
                          ),
                        ),
                        Icon(widget.icon, size: 24, color: fg),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: OdysseyType.sans(13, weight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloodPainter extends CustomPainter {
  _FloodPainter({required this.center, required this.t, required this.color});

  final Offset center;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    canvas.drawCircle(
      center,
      size.longestSide * 1.2 * Curves.easeOut.transform(t),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FloodPainter old) => old.t != t || old.center != center;
}

// Segmented control ────────────────────────────────────────────────────────

/// Equal-width options in a pill. The lime highlight glides to the one you
/// pick, and the content below can cross-fade with it.
class SegmentedControl extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final n = options.length;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: AppColors.surface,
        shape: StadiumBorder(side: BorderSide(color: AppColors.input)),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * selected / (n - 1), 0),
            duration: AppMotion.reduced(context)
                ? Duration.zero
                : AppMotion.enter,
            curve: Curves.easeOutBack,
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: AppColors.accent,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () {
                        if (i == selected) return;
                        HapticFeedback.selectionClick();
                        onChanged(i);
                      },
                      child: Center(
                        child: Text(
                          options[i],
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: OdysseyType.sans(
                            13,
                            color: i == selected
                                ? AppColors.onAccent
                                : AppColors.foreground,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// Numbers ──────────────────────────────────────────────────────────────────

/// A big figure that rolls into place digit by digit, on load and whenever
/// it changes. [unit] sits beside it at 60% size, muted.
class StatNumber extends StatelessWidget {
  const StatNumber(
    this.value, {
    super.key,
    this.unit,
    this.size = 64,
    this.color,
    this.unitColor,
  });

  final String value;
  final String? unit;
  final double size;
  final Color? color;
  final Color? unitColor;

  @override
  Widget build(BuildContext context) {
    final style = OdysseyType.display(
      size,
      color: color,
      weight: FontWeight.w700,
      height: 1,
    );
    return Semantics(
      liveRegion: true,
      label: unit == null ? value : '$value $unit',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          RollingText(value, style: style),
          if (unit != null) ...[
            SizedBox(width: size * 0.12),
            Text(
              unit!,
              style: OdysseyType.display(
                size * 0.6,
                color: unitColor ?? AppColors.muted,
                weight: FontWeight.w600,
                height: 1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Text whose digits roll like a counter. Other characters just appear.
class RollingText extends StatelessWidget {
  const RollingText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return Text(text, style: style);
    final chars = text.characters.toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < chars.length; i++)
          int.tryParse(chars[i]) == null
              ? Text(chars[i], style: style)
              : _Digit(
                  key: ValueKey('${chars.length - i}'),
                  digit: int.parse(chars[i]),
                  style: style,
                  delay: i,
                ),
      ],
    );
  }
}

class _Digit extends StatefulWidget {
  const _Digit({
    super.key,
    required this.digit,
    required this.style,
    required this.delay,
  });

  final int digit;
  final TextStyle style;
  final int delay;

  @override
  State<_Digit> createState() => _DigitState();
}

class _DigitState extends State<_Digit> {
  double _from = 0;

  @override
  void didUpdateWidget(_Digit old) {
    super.didUpdateWidget(old);
    if (old.digit != widget.digit) _from = old.digit.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: '0', style: widget.style),
      textDirection: TextDirection.ltr,
    )..layout();
    final h = painter.height;
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.digit),
      tween: Tween(begin: _from, end: widget.digit.toDouble()),
      duration: Duration(milliseconds: 420 + widget.delay * 40),
      curve: AppMotion.ease,
      builder: (context, v, _) => SizedBox(
        width: painter.width,
        height: h,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: h * 10,
            child: Transform.translate(
              offset: Offset(0, -v * h),
              child: Column(
                children: [
                  for (var d = 0; d < 10; d++)
                    SizedBox(
                      height: h,
                      child: Text('$d', style: widget.style),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Hero card ────────────────────────────────────────────────────────────────

/// The near-black card that holds a screen's key number. A faint engraved
/// pattern, one lime sparkle that twinkles now and then, a sheen that
/// sweeps across, and a gentle tilt toward your finger or pointer. Use
/// one per screen at most.
class InkHeroCard extends StatefulWidget {
  const InkHeroCard({
    super.key,
    required this.child,
    this.tabLabel,
    this.onTab,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;

  /// The pill in the folder tab on the top edge, e.g. "+ Add stop".
  final String? tabLabel;
  final VoidCallback? onTab;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<InkHeroCard> createState() => _InkHeroCardState();
}

class _InkHeroCardState extends State<InkHeroCard>
    with TickerProviderStateMixin {
  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  Offset _tilt = Offset.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Once, as the card appears — an endless loop would keep Home
      // repainting for as long as it's open.
      if (mounted && !AppMotion.reduced(context)) _ambient.forward();
    });
  }

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  void _point(Offset local, Size size) {
    if (AppMotion.reduced(context)) return;
    final dx = (local.dx / size.width - 0.5).clamp(-0.5, 0.5);
    final dy = (local.dy / size.height - 0.5).clamp(-0.5, 0.5);
    setState(() => _tilt = Offset(dx, dy));
  }

  @override
  Widget build(BuildContext context) {
    final hasTab = widget.tabLabel != null;
    final card = LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, 200);
        return MouseRegion(
          onHover: (e) => _point(e.localPosition, size),
          onExit: (_) => setState(() => _tilt = Offset.zero),
          child: Listener(
            onPointerMove: (e) => _point(e.localPosition, size),
            onPointerUp: (_) => setState(() => _tilt = Offset.zero),
            onPointerCancel: (_) => setState(() => _tilt = Offset.zero),
            child: TweenAnimationBuilder<Offset>(
              tween: Tween(end: _tilt),
              duration: AppMotion.enter,
              curve: AppMotion.ease,
              builder: (context, t, child) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(-t.dy * 0.2) // up to about 6°
                  ..rotateY(t.dx * 0.2),
                child: child,
              ),
              child: Press(
                enabled: widget.onTap != null,
                child: Material(
                  color: AppColors.inkCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(AppRadius.hero),
                      topRight: Radius.circular(hasTab ? 0 : AppRadius.hero),
                      bottomLeft: const Radius.circular(AppRadius.hero),
                      bottomRight: const Radius.circular(AppRadius.hero),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.onTap,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _EngravedPainter(
                                line: AppColors.onInkCard.withValues(
                                  alpha: 0.06,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: _ambient,
                              builder: (context, _) => CustomPaint(
                                painter: _SheenPainter(_ambient.value),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 24,
                          top: hasTab ? 20 : 24,
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: _ambient,
                              builder: (context, _) {
                                // A quick twinkle once every cycle.
                                final p = _ambient.value;
                                final twinkle = p > 0.9
                                    ? math.sin((p - 0.9) / 0.1 * math.pi)
                                    : 0.0;
                                return Transform.scale(
                                  scale: 1 + twinkle * 0.5,
                                  child: Transform.rotate(
                                    angle: twinkle * 0.6,
                                    child: CustomPaint(
                                      size: const Size(18, 18),
                                      painter: _SparklePainter(
                                        AppColors.accent,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: widget.child,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    return Semantics(
      label: widget.semanticLabel,
      child: hasTab
          ? FolderTab(
              color: AppColors.inkCard,
              label: widget.tabLabel!,
              onTap: widget.onTab!,
              radius: AppRadius.hero,
              child: card,
            )
          : card,
    );
  }
}

/// A tab on a card's top edge holding a small lime pill action.
class FolderTab extends StatelessWidget {
  const FolderTab({
    super.key,
    required this.color,
    required this.label,
    required this.onTap,
    required this.child,
    this.radius = AppRadius.card,
  });

  final Color color;
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(radius * 0.75),
            ),
          ),
          child: Press(
            child: Material(
              color: AppColors.accent,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: AppColors.onAccent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          label,
                          style: OdysseyType.sans(
                            13,
                            color: AppColors.onAccent,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _EngravedPainter extends CustomPainter {
  _EngravedPainter({required this.line});

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // Contour-like rings off the bottom-right corner.
    final c = Offset(size.width * 0.95, size.height * 1.1);
    for (var r = 40.0; r < size.longestSide * 1.4; r += 14) {
      canvas.drawCircle(c, r, p);
    }
  }

  @override
  bool shouldRepaint(_EngravedPainter old) => old.line != line;
}

/// A soft band of light that sweeps across the card once.
class _SheenPainter extends CustomPainter {
  _SheenPainter(this.sheen);

  final double sheen;

  @override
  void paint(Canvas canvas, Size size) {
    if (sheen > 0 && sheen < 0.35) {
      final x = (sheen / 0.35) * (size.width + 200) - 100;
      final rect = Rect.fromLTWH(x - 80, 0, 160, size.height);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            rect.centerLeft,
            rect.centerRight,
            [
              Colors.transparent,
              Colors.white.withValues(alpha: 0.06),
              Colors.transparent,
            ],
            [0, 0.5, 1],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_SheenPainter old) => old.sheen != sheen;
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}

// People ───────────────────────────────────────────────────────────────────

/// A horizontal row of round avatars with names underneath.
class AvatarRow extends StatelessWidget {
  const AvatarRow({super.key, required this.people, required this.onTap});

  final List<Person> people;
  final ValueChanged<Person> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
        itemCount: people.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.l),
        itemBuilder: (context, i) => Semantics(
          button: true,
          label: 'Open ${people[i].name}\'s profile',
          excludeSemantics: true,
          child: Press(
            child: GestureDetector(
              onTap: () => onTap(people[i]),
              child: SizedBox(
                width: 64,
                child: Column(
                  children: [
                    Avatar(people[i], size: 60),
                    const SizedBox(height: 8),
                    Text(
                      people[i].firstName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OdysseyType.sans(13, weight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Lists ────────────────────────────────────────────────────────────────────

/// A row: a round icon, a title and date, and a value on the right.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.value,
    this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? value;
  final VoidCallback? onTap;

  /// Lime icon circle, for the one row that matters most.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.input),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              IconTile(
                icon,
                size: 48,
                background: highlight ? AppColors.accent : AppColors.surface2,
                color: highlight ? AppColors.onAccent : AppColors.foreground,
              ),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OdysseyType.sans(15, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OdysseyType.sans(13, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: AppSpace.m),
                Text(
                  value!,
                  style: OdysseyType.sans(15, weight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// An action revealed by swiping a row left.
class SwipeAction {
  const SwipeAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;
}

/// Swipe left to reveal actions; it snaps open or shut. The actions only
/// exist while the row is pulled open, in their own rounded panel, so
/// nothing peeks out around the row's corners at rest. The same actions
/// are offered to screen readers, so swiping is never the only way.
class SwipeRow extends StatefulWidget {
  const SwipeRow({
    super.key,
    required this.child,
    required this.actions,
    this.radius = AppRadius.card,
  });

  final Widget child;
  final List<SwipeAction> actions;

  /// Corner radius of the action panel; match the row's own.
  final double radius;

  @override
  State<SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<SwipeRow>
    with SingleTickerProviderStateMixin {
  static const _actionWidth = 80.0;
  static const _gap = 8.0;
  late final _c = AnimationController(vsync: this, duration: AppMotion.enter);
  double get _open => _actionWidth * widget.actions.length + _gap;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _settle(double velocity) {
    final shouldOpen = velocity < -300 || (velocity <= 300 && _c.value > 0.4);
    _c.animateTo(shouldOpen ? 1 : 0, curve: AppMotion.ease);
  }

  Widget _action(SwipeAction a) {
    final fg = a.danger ? Colors.white : AppColors.onInkCard;
    return Material(
      color: a.danger ? AppColors.danger : AppColors.inkCard,
      child: InkWell(
        onTap: () {
          _c.animateTo(0, curve: AppMotion.ease);
          a.onTap();
        },
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(a.icon, color: fg, size: 20),
                  const SizedBox(height: 4),
                  Text(
                    a.label,
                    style: OdysseyType.sans(
                      12,
                      color: fg,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: {
        for (final a in widget.actions)
          CustomSemanticsAction(label: a.label): a.onTap,
      },
      child: GestureDetector(
        onHorizontalDragUpdate: (d) {
          _c.value = (_c.value - d.primaryDelta! / _open).clamp(0, 1);
        },
        onHorizontalDragEnd: (d) => _settle(d.primaryVelocity ?? 0),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final width = _c.value * _open - _gap;
                  if (width <= 0) return const SizedBox.shrink();
                  return Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: width,
                      child: ExcludeSemantics(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(widget.radius),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final a in widget.actions)
                                Expanded(child: _action(a)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            AnimatedBuilder(
              animation: _c,
              builder: (context, child) => Transform.translate(
                offset: Offset(-_c.value * _open, 0),
                child: child,
              ),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}

// Loading ──────────────────────────────────────────────────────────────────

/// A soft shimmer that sweeps over skeleton shapes while content loads.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !AppMotion.reduced(context)) _c.repeat();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(-1.5 + _c.value * 3, 0),
            end: Alignment(-0.5 + _c.value * 3, 0),
            colors: [AppColors.surface2, AppColors.surface, AppColors.surface2],
          ).createShader(rect),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// A placeholder block in a skeleton.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppRadius.input,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

// Empty states ─────────────────────────────────────────────────────────────

enum LineArt { pin, book, route, calendar, bookmark, search, cloudOff, check }

/// A line illustration — 2px ink strokes on a lime disc — that draws
/// itself on, then a title, one line, and one clear next step.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.art,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final LineArt art;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.screen,
        vertical: AppSpace.section,
      ),
      child: Column(
        children: [
          LineIllustration(art: art, size: 120),
          const SizedBox(height: AppSpace.l),
          Text(
            title,
            textAlign: TextAlign.center,
            style: OdysseyType.display(20, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.s),
          Text(
            body,
            textAlign: TextAlign.center,
            style: OdysseyType.sans(15, color: AppColors.muted, height: 1.45),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpace.l),
            AppButton(label: actionLabel!, onPressed: onAction, expand: false),
          ],
        ],
      ),
    );
  }
}

/// A single-stroke drawing on a lime disc. It draws itself on once.
class LineIllustration extends StatelessWidget {
  const LineIllustration({
    super.key,
    required this.art,
    this.size = 120,
    this.disc = true,
  });

  final LineArt art;
  final double size;
  final bool disc;

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reduce ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 500),
        curve: AppMotion.ease,
        builder: (context, t, _) => Container(
          width: size,
          height: size,
          decoration: disc
              ? BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)
              : null,
          child: CustomPaint(painter: _ArtPainter(art, t, AppColors.onAccent)),
        ),
      ),
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.t, this.color);

  final LineArt art;
  final double t;
  final Color color;

  Path _path(Size s) {
    final w = s.width, h = s.height;
    final p = Path();
    switch (art) {
      case LineArt.pin:
        p
          ..moveTo(w * .5, h * .72)
          ..cubicTo(w * .3, h * .5, w * .32, h * .38, w * .32, h * .38)
          ..arcToPoint(
            Offset(w * .68, h * .38),
            radius: Radius.circular(w * .18),
          )
          ..cubicTo(w * .68, h * .38, w * .7, h * .5, w * .5, h * .72)
          ..addOval(
            Rect.fromCircle(center: Offset(w * .5, h * .38), radius: w * .06),
          )
          ..moveTo(w * .28, h * .8)
          ..lineTo(w * .72, h * .8);
      case LineArt.book:
        p
          ..moveTo(w * .5, h * .34)
          ..cubicTo(w * .42, h * .3, w * .3, h * .3, w * .24, h * .33)
          ..lineTo(w * .24, h * .7)
          ..cubicTo(w * .3, h * .67, w * .42, h * .67, w * .5, h * .71)
          ..cubicTo(w * .58, h * .67, w * .7, h * .67, w * .76, h * .7)
          ..lineTo(w * .76, h * .33)
          ..cubicTo(w * .7, h * .3, w * .58, h * .3, w * .5, h * .34)
          ..lineTo(w * .5, h * .71);
      case LineArt.route:
        p
          ..addOval(
            Rect.fromCircle(center: Offset(w * .3, h * .66), radius: w * .05),
          )
          ..moveTo(w * .34, h * .62)
          ..cubicTo(w * .5, h * .5, w * .4, h * .4, w * .56, h * .36)
          ..addOval(
            Rect.fromCircle(center: Offset(w * .66, h * .34), radius: w * .07),
          );
      case LineArt.calendar:
        p
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(w * .26, h * .3, w * .48, h * .44),
              Radius.circular(w * .06),
            ),
          )
          ..moveTo(w * .26, h * .42)
          ..lineTo(w * .74, h * .42)
          ..moveTo(w * .38, h * .24)
          ..lineTo(w * .38, h * .34)
          ..moveTo(w * .62, h * .24)
          ..lineTo(w * .62, h * .34);
      case LineArt.bookmark:
        p
          ..moveTo(w * .36, h * .26)
          ..lineTo(w * .64, h * .26)
          ..lineTo(w * .64, h * .74)
          ..lineTo(w * .5, h * .62)
          ..lineTo(w * .36, h * .74)
          ..close();
      case LineArt.search:
        p
          ..addOval(
            Rect.fromCircle(center: Offset(w * .46, h * .46), radius: w * .15),
          )
          ..moveTo(w * .57, h * .57)
          ..lineTo(w * .7, h * .7);
      case LineArt.cloudOff:
        p
          ..moveTo(w * .3, h * .62)
          ..cubicTo(w * .2, h * .62, w * .2, h * .46, w * .32, h * .46)
          ..cubicTo(w * .34, h * .32, w * .56, h * .3, w * .6, h * .42)
          ..cubicTo(w * .76, h * .4, w * .8, h * .62, w * .66, h * .62)
          ..close()
          ..moveTo(w * .26, h * .3)
          ..lineTo(w * .74, h * .74);
      case LineArt.check:
        p
          ..moveTo(w * .3, h * .52)
          ..lineTo(w * .44, h * .66)
          ..lineTo(w * .72, h * .36);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = art == LineArt.check ? 6 : 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final metric in _path(size).computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.t != t || old.art != art || old.color != color;
}

/// A moment of success: a check draws itself, the card settles with a
/// bounce, and the phone gives a small tap.
Future<void> showSuccess(BuildContext context, String message) async {
  HapticFeedback.mediumImpact();
  final overlay = Overlay.of(context);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) =>
        _SuccessToast(message: message, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

class _SuccessToast extends StatefulWidget {
  const _SuccessToast({required this.message, required this.onDone});

  final String message;
  final VoidCallback onDone;

  @override
  State<_SuccessToast> createState() => _SuccessToastState();
}

class _SuccessToastState extends State<_SuccessToast>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = _c.value;
            final inT = (v / 0.25).clamp(0.0, 1.0);
            final outT = ((v - 0.82) / 0.18).clamp(0.0, 1.0);
            final scale = Curves.elasticOut.transform(inT) * (1 - outT * 0.1);
            return Opacity(
              opacity: (1 - outT) * inT.clamp(0, 1),
              child: Transform.scale(
                scale: 0.6 + 0.4 * scale,
                child: Semantics(
                  liveRegion: true,
                  label: widget.message,
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.inkCard,
                      borderRadius: BorderRadius.circular(AppRadius.hero),
                      boxShadow: AppShadow.e2,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                          ),
                          child: CustomPaint(
                            painter: _ArtPainter(
                              LineArt.check,
                              ((v - 0.12) / 0.3).clamp(0.0, 1.0),
                              AppColors.onAccent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Material(
                          type: MaterialType.transparency,
                          child: Text(
                            widget.message,
                            textAlign: TextAlign.center,
                            style: OdysseyType.sans(
                              15,
                              color: AppColors.onInkCard,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// Toggles ──────────────────────────────────────────────────────────────────

/// A switch whose knob springs across. Use inside a row with its label;
/// the whole row is one control for screen readers.
class SpringSwitch extends StatelessWidget {
  const SpringSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: AnimatedContainer(
          duration: AppMotion.enter,
          width: 56,
          height: 32,
          padding: const EdgeInsets.all(4),
          decoration: ShapeDecoration(
            color: value ? AppColors.accent : AppColors.surface2,
            shape: StadiumBorder(
              side: BorderSide(
                color: value ? AppColors.accent : AppColors.input,
              ),
            ),
          ),
          child: AnimatedAlign(
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            duration: AppMotion.reduced(context)
                ? Duration.zero
                : const Duration(milliseconds: 380),
            curve: Curves.elasticOut,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: value ? AppColors.onAccent : AppColors.input,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Charts ───────────────────────────────────────────────────────────────────

/// Bars that grow from the baseline one after another. Drag across or tap
/// to scrub: the bar under your finger lifts and a lime pill shows its
/// value, with a dashed guide line. [summary] describes the chart in words
/// for screen readers.
class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.summary,
    this.secondary,
    this.format,
    this.height = 180,
  });

  final List<double> values;
  final List<String> labels;

  /// A second series drawn inside each bar, e.g. how much was written up.
  final List<double>? secondary;
  final String summary;
  final String Function(int i)? format;
  final double height;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _selected;

  void _pick(Offset local, double width) {
    final n = widget.values.length;
    final i = (local.dx / width * n).floor().clamp(0, n - 1);
    if (i != _selected) {
      HapticFeedback.selectionClick();
      setState(() => _selected = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxV = widget.values.fold<double>(1, math.max);
    final n = widget.values.length;
    final reduce = AppMotion.reduced(context);
    return Semantics(
      label: widget.summary,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final slot = w / n;
          return GestureDetector(
            onTapDown: (d) => _pick(d.localPosition, w),
            onHorizontalDragUpdate: (d) => _pick(d.localPosition, w),
            child: SizedBox(
              height: widget.height + 64,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i < n; i++)
                    Positioned(
                      left: slot * i + slot * 0.18,
                      width: slot * 0.64,
                      bottom: 24,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: reduce ? 1 : 0, end: 1),
                        duration: Duration(milliseconds: 380 + i * 40),
                        curve: AppMotion.ease,
                        builder: (context, t, _) {
                          final h =
                              math.max(
                                4.0,
                                widget.values[i] / maxV * widget.height,
                              ) *
                              t;
                          final inner = widget.secondary == null
                              ? 0.0
                              : math.min(
                                  h,
                                  widget.secondary![i] /
                                      maxV *
                                      widget.height *
                                      t,
                                );
                          final selected = i == _selected;
                          return AnimatedSlide(
                            offset: Offset(0, selected ? -0.03 : 0),
                            duration: AppMotion.micro,
                            child: Container(
                              height: h,
                              alignment: Alignment.bottomCenter,
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.accent
                                    : AppColors.surface2,
                                borderRadius: BorderRadius.circular(
                                  slot * 0.32,
                                ),
                              ),
                              child: inner <= 0
                                  ? null
                                  : Container(
                                      height: inner,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? AppColors.accentStrong
                                            : AppColors.foreground,
                                        borderRadius: BorderRadius.circular(
                                          slot * 0.32,
                                        ),
                                      ),
                                    ),
                            ),
                          );
                        },
                      ),
                    ),
                  for (var i = 0; i < n; i++)
                    Positioned(
                      left: slot * i,
                      width: slot,
                      bottom: 0,
                      child: Text(
                        widget.labels[i],
                        textAlign: TextAlign.center,
                        style: OdysseyType.sans(
                          12,
                          color: i == _selected
                              ? AppColors.foreground
                              : AppColors.muted,
                          weight: i == _selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  if (_selected != null) ...[
                    Positioned(
                      left: slot * _selected! + slot / 2 - 0.5,
                      top: 36,
                      bottom: 24,
                      child: CustomPaint(
                        size: const Size(1, double.infinity),
                        painter: _DashPainter(AppColors.foreground),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: (slot * _selected! + slot / 2 - 60).clamp(
                        0,
                        w - 120,
                      ),
                      width: 120,
                      child: Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: ShapeDecoration(
                            color: AppColors.accent,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            widget.format?.call(_selected!) ??
                                widget.values[_selected!].toStringAsFixed(0),
                            textAlign: TextAlign.center,
                            style: OdysseyType.sans(
                              13,
                              color: AppColors.onAccent,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(Offset(0, y), Offset(0, math.min(y + 4, size.height)), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// A ring that sweeps to [value] (0–1), with text in the middle. Drawn for
/// ink cards: a lime arc on a faint track.
class RingChart extends StatelessWidget {
  const RingChart({
    super.key,
    required this.value,
    required this.center,
    this.size = 120,
  });

  final double value;
  final Widget center;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: AppMotion.reduced(context) ? value : 0, end: value),
      duration: const Duration(milliseconds: 500),
      curve: AppMotion.ease,
      builder: (context, v, child) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(
          v,
          AppColors.accent,
          AppColors.onInkCard.withValues(alpha: 0.14),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(child: child),
        ),
      ),
      child: center,
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track);

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.1;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}

/// Small dots toward a goal: filled for done, outlined for still to do.
class ProgressDots extends StatelessWidget {
  const ProgressDots({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$done of $total',
      excludeSemantics: true,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: Duration(milliseconds: 200 + i * 40),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < done ? AppColors.foreground : Colors.transparent,
                border: Border.all(color: AppColors.foreground, width: 1.5),
              ),
            ),
        ],
      ),
    );
  }
}

// Headers ──────────────────────────────────────────────────────────────────

/// A large page title that shrinks into a compact, blurred header as the
/// page scrolls. Use as the first sliver.
class CollapsingTitle extends StatelessWidget {
  const CollapsingTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final expanded = subtitle == null ? 112.0 : 136.0;
    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      expandedHeight: expanded,
      toolbarHeight: 64,
      leading: showBack
          ? Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Center(
                child: RoundIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
            )
          : null,
      leadingWidth: showBack ? 64 : 0,
      actions: [...actions, const SizedBox(width: 8)],
      flexibleSpace: LayoutBuilder(
        builder: (context, box) {
          final t = ((box.maxHeight - 64 - top) / (expanded - 64)).clamp(
            0.0,
            1.0,
          );
          return ClipRect(
            child: RepaintBoundary(
              child: Container(
                color: AppColors.background.withValues(alpha: 0.97 + 0.03 * t),
                padding: EdgeInsets.only(
                  left: showBack && t < 0.5 ? 72 : AppSpace.screen,
                  right: AppSpace.screen,
                  bottom: 12 + 8 * t,
                ),
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OdysseyType.display(
                          32,
                          weight: FontWeight.w700,
                        ).copyWith(fontSize: 20 + 12 * t),
                      ),
                    ),
                    if (subtitle != null && t > 0.6)
                      Opacity(
                        opacity: ((t - 0.6) / 0.4).clamp(0, 1),
                        child: Text(
                          subtitle!,
                          style: OdysseyType.sans(15, color: AppColors.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The main action of a page, pinned at the bottom where a thumb can reach.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: AppColors.background),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            AppSpace.m,
            AppSpace.screen,
            AppSpace.m,
          ),
          child: child,
        ),
      ),
    );
  }
}
