import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_shell.dart';
import '../data/app_store.dart';
import '../data/intro_prefs.dart';
import '../theme/odyssey_theme.dart';
import '../widgets/motion.dart';

class _Step {
  const _Step(this.lines, this.arrowAfter, this.body, this.art);

  /// The headline, one entry per line. A small arrow pill sits inline
  /// after the word at [arrowAfter] (line, word index).
  final List<String> lines;
  final (int, int) arrowAfter;
  final String body;
  final _Art art;
}

enum _Art { pin, page, days }

const _steps = [
  _Step(
    ['Pin it where', 'it happened.'],
    (1, 0),
    'Every story starts on the map, so you and others can always find the place again.',
    _Art.pin,
  ),
  _Step(
    ['Write it like', 'an article.'],
    (0, 1),
    'Photos between paragraphs, words in bold or italic, a friend as co-writer.',
    _Art.page,
  ),
  _Step(
    ['Plan days.', 'Get nudged.'],
    (1, 0),
    'Pin each stop of a trip, then write each day up while it\'s fresh. Choose your reminders:',
    _Art.days,
  ),
];

/// Three lime pages that show what Odyssey is for. Skip at any time; the
/// last page chooses reminders and can turn the tour off for good.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.name});

  final String name;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  final _pager = PageController();
  final _store = AppStore.instance;
  late ReminderSettings _reminders = _store.reminders.value;
  late final _nudge = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  int _index = 0;
  bool _dontShow = false;
  bool _leaving = false;

  bool get _last => _index == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    IntroPrefs.markSeen();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !AppMotion.reduced(context)) _nudge.repeat();
    });
  }

  @override
  void dispose() {
    _pager.dispose();
    _nudge.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_last) {
      _finish();
    } else if (AppMotion.reduced(context)) {
      _pager.jumpToPage(_index + 1);
    } else {
      _pager.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: AppMotion.ease,
      );
    }
  }

  Future<void> _finish() async {
    if (_leaving) return;
    _leaving = true;
    _store.setReminders(_reminders);
    if (_dontShow) await IntroPrefs.hideForGood();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: AppMotion.enter,
        pageBuilder: (context, _, _) => const AppShell(),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lime = AppColors.accent;
    final ink = AppColors.onAccent;
    return AnnotatedRegion(
      value: const SystemUiOverlayStyleDark(),
      child: Scaffold(
        backgroundColor: lime,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  AppSpace.s,
                  AppSpace.s,
                  0,
                ),
                child: Row(
                  children: [
                    _Progress(pager: _pager, count: _steps.length, color: ink),
                    const Spacer(),
                    if (!_last)
                      TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                          foregroundColor: ink,
                          minimumSize: const Size(64, 48),
                        ),
                        child: Text(
                          'Skip',
                          style: OdysseyType.sans(
                            15,
                            color: ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pager,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => _StepPage(
                    step: _steps[i],
                    index: i,
                    pager: _pager,
                    welcome: i == 0 && widget.name.isNotEmpty
                        ? 'Welcome, ${widget.name}'
                        : null,
                    extra: i == _steps.length - 1
                        ? _ReminderChoices(
                            value: _reminders,
                            dontShow: _dontShow,
                            onChanged: (r) => setState(() => _reminders = r),
                            onDontShow: (v) => setState(() => _dontShow = v),
                          )
                        : null,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  0,
                  AppSpace.screen,
                  AppSpace.l,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _last
                            ? 'Start exploring'
                            : 'Step ${_index + 1} of ${_steps.length}',
                        style: OdysseyType.sans(
                          15,
                          color: ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: _last ? 'Start exploring' : 'Next',
                      excludeSemantics: true,
                      child: Press(
                        child: Material(
                          color: AppColors.inkCard,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _next,
                            child: SizedBox(
                              width: 72,
                              height: 72,
                              child: AnimatedBuilder(
                                animation: _nudge,
                                builder: (context, child) {
                                  // A small, patient nudge to the right.
                                  final t = _nudge.value;
                                  final dx = t < 0.3
                                      ? math.sin(t / 0.3 * math.pi) * 5
                                      : 0.0;
                                  return Transform.translate(
                                    offset: Offset(dx, 0),
                                    child: child,
                                  );
                                },
                                child: Icon(
                                  _last
                                      ? Icons.check_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 28,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dark status bar icons on lime.
class SystemUiOverlayStyleDark extends SystemUiOverlayStyle {
  const SystemUiOverlayStyleDark()
    : super(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.dark,
      );
}

/// Dots that stretch into a progress bar as you swipe.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.pager,
    required this.count,
    required this.color,
  });

  final PageController pager;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pager,
      builder: (context, _) {
        final page = pager.hasClients && pager.position.haveDimensions
            ? pager.page ?? 0
            : 0.0;
        return Semantics(
          label: 'Step ${page.round() + 1} of $count',
          excludeSemantics: true,
          child: Row(
            children: [
              for (var i = 0; i < count; i++)
                Container(
                  width: 10 + 26 * (1 - (page - i).abs()).clamp(0.0, 1.0),
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: i <= page.round()
                        ? color
                        : color.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StepPage extends StatelessWidget {
  const _StepPage({
    required this.step,
    required this.index,
    required this.pager,
    this.welcome,
    this.extra,
  });

  final _Step step;
  final int index;
  final PageController pager;
  final String? welcome;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.onAccent;
    final headline = OdysseyType.display(
      44,
      color: ink,
      weight: FontWeight.w700,
      height: 1.02,
    );
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: math.min(260, box.maxHeight * 0.42),
                child: _Parallax(pager: pager, index: index, art: step.art),
              ),
              if (welcome != null) ...[
                Text(
                  welcome!,
                  style: OdysseyType.sans(
                    15,
                    color: ink,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpace.s),
              ],
              Semantics(
                header: true,
                label: step.lines.join(' '),
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var l = 0; l < step.lines.length; l++)
                      _RevealLine(
                        key: ValueKey('$index-$l'),
                        delay: l,
                        child: _LineWithArrow(
                          text: step.lines[l],
                          arrowAfter: step.arrowAfter.$1 == l
                              ? step.arrowAfter.$2
                              : null,
                          style: headline,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.m),
              Text(
                step.body,
                style: OdysseyType.sans(17, color: ink, height: 1.45),
              ),
              if (extra != null) ...[
                const SizedBox(height: AppSpace.l),
                extra!,
              ],
              const SizedBox(height: AppSpace.l),
            ],
          ),
        ),
      ),
    );
  }
}

/// A headline line that slides up from behind a mask.
class _RevealLine extends StatelessWidget {
  const _RevealLine({super.key, required this.delay, required this.child});

  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: Duration(milliseconds: 420 + delay * 60),
        curve: AppMotion.ease,
        builder: (context, t, child) =>
            FractionalTranslation(translation: Offset(0, t), child: child),
        child: child,
      ),
    );
  }
}

/// A line of the headline with an ink pill holding a lime arrow, inline.
class _LineWithArrow extends StatelessWidget {
  const _LineWithArrow({
    required this.text,
    required this.style,
    this.arrowAfter,
  });

  final String text;
  final TextStyle style;
  final int? arrowAfter;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          for (var w = 0; w < words.length; w++) ...[
            TextSpan(text: w == 0 ? words[w] : ' ${words[w]}'),
            if (arrowAfter == w)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.inkCard,
                    shape: const StadiumBorder(),
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.accent,
                    size: 28,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The illustration in three layers that move at different speeds as you
/// swipe.
class _Parallax extends StatelessWidget {
  const _Parallax({
    required this.pager,
    required this.index,
    required this.art,
  });

  final PageController pager;
  final int index;
  final _Art art;

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: pager,
        builder: (context, _) {
          final page = pager.hasClients && pager.position.haveDimensions
              ? pager.page ?? 0
              : 0.0;
          final d = reduce ? 0.0 : (page - index).clamp(-1.0, 1.0);
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: reduce ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 500),
            curve: AppMotion.ease,
            builder: (context, draw, _) => Stack(
              alignment: Alignment.center,
              children: [
                for (var layer = 0; layer < 3; layer++)
                  Transform.translate(
                    offset: Offset(-d * 120 * (layer + 1) / 3, 0),
                    child: CustomPaint(
                      size: const Size(260, 220),
                      painter: _ArtLayer(art, layer, draw, AppColors.onAccent),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ArtLayer extends CustomPainter {
  _ArtLayer(this.art, this.layer, this.t, this.color);

  final _Art art;
  final int layer;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stroke = Paint()
      ..color = color.withValues(alpha: layer == 0 ? 0.35 : 1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = layer == 2 ? 3 : 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p = Path();
    if (layer == 0) {
      // Back: soft contour lines.
      for (var i = 0; i < 4; i++) {
        p
          ..moveTo(0, h * (0.3 + i * 0.16))
          ..cubicTo(
            w * 0.3,
            h * (0.2 + i * 0.16),
            w * 0.6,
            h * (0.42 + i * 0.16),
            w,
            h * (0.3 + i * 0.16),
          );
      }
    } else {
      switch (art) {
        case _Art.pin:
          if (layer == 1) {
            p
              ..moveTo(w * 0.12, h * 0.82)
              ..cubicTo(w * 0.3, h * 0.6, w * 0.42, h * 0.9, w * 0.56, h * 0.7);
            for (var i = 0; i < 5; i++) {
              p.addOval(
                Rect.fromCircle(
                  center: Offset(w * (0.14 + i * 0.1), h * (0.8 - i * 0.03)),
                  radius: 2,
                ),
              );
            }
          } else {
            p
              ..moveTo(w * 0.66, h * 0.72)
              ..cubicTo(
                w * 0.52,
                h * 0.52,
                w * 0.52,
                h * 0.38,
                w * 0.52,
                h * 0.38,
              )
              ..arcToPoint(
                Offset(w * 0.8, h * 0.38),
                radius: Radius.circular(w * 0.14),
              )
              ..cubicTo(
                w * 0.8,
                h * 0.38,
                w * 0.8,
                h * 0.52,
                w * 0.66,
                h * 0.72,
              )
              ..addOval(
                Rect.fromCircle(
                  center: Offset(w * 0.66, h * 0.38),
                  radius: w * 0.045,
                ),
              );
          }
        case _Art.page:
          if (layer == 1) {
            p.addRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(w * 0.2, h * 0.12, w * 0.6, h * 0.76),
                const Radius.circular(18),
              ),
            );
          } else {
            p
              ..addRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(w * 0.28, h * 0.22, w * 0.44, h * 0.26),
                  const Radius.circular(10),
                ),
              )
              ..moveTo(w * 0.32, h * 0.42)
              ..lineTo(w * 0.42, h * 0.33)
              ..lineTo(w * 0.52, h * 0.41)
              ..lineTo(w * 0.58, h * 0.36)
              ..lineTo(w * 0.68, h * 0.44);
            for (var i = 0; i < 3; i++) {
              p
                ..moveTo(w * 0.28, h * (0.58 + i * 0.09))
                ..lineTo(w * (i == 2 ? 0.56 : 0.72), h * (0.58 + i * 0.09));
            }
          }
        case _Art.days:
          if (layer == 1) {
            for (var i = 0; i < 3; i++) {
              p.addRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(
                    w * 0.12,
                    h * (0.14 + i * 0.26),
                    w * 0.76,
                    h * 0.2,
                  ),
                  const Radius.circular(14),
                ),
              );
            }
          } else {
            for (var i = 0; i < 3; i++) {
              p
                ..addOval(
                  Rect.fromCircle(
                    center: Offset(w * 0.22, h * (0.24 + i * 0.26)),
                    radius: 8,
                  ),
                )
                ..moveTo(w * 0.32, h * (0.24 + i * 0.26))
                ..lineTo(w * (0.62 + i * 0.06), h * (0.24 + i * 0.26));
            }
          }
      }
    }
    for (final m in p.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), stroke);
    }
  }

  @override
  bool shouldRepaint(_ArtLayer old) =>
      old.t != t || old.color != color || old.art != art;
}

/// Reminder pills (ink when on) and "Don't show this again", on lime.
class _ReminderChoices extends StatelessWidget {
  const _ReminderChoices({
    required this.value,
    required this.dontShow,
    required this.onChanged,
    required this.onDontShow,
  });

  final ReminderSettings value;
  final bool dontShow;
  final ValueChanged<ReminderSettings> onChanged;
  final ValueChanged<bool> onDontShow;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.onAccent;
    Widget pill(String label, bool on, ValueChanged<bool> set) => Semantics(
      toggled: on,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Press(
        child: Material(
          color: on ? AppColors.inkCard : Colors.transparent,
          shape: StadiumBorder(side: BorderSide(color: ink, width: 1.5)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              set(!on);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      on ? Icons.check_rounded : Icons.add_rounded,
                      size: 18,
                      color: on ? AppColors.accent : ink,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: OdysseyType.sans(
                        15,
                        color: on ? AppColors.onInkCard : ink,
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
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpace.s,
          runSpacing: AppSpace.s,
          children: [
            pill(
              'After each travel day',
              value.afterEachDay,
              (v) => onChanged(value.copyWith(afterEachDay: v)),
            ),
            pill(
              'When a trip ends',
              value.whenTripEnds,
              (v) => onChanged(value.copyWith(whenTripEnds: v)),
            ),
            pill(
              'Unfinished drafts',
              value.drafts,
              (v) => onChanged(value.copyWith(drafts: v)),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.m),
        MergeSemantics(
          child: InkWell(
            onTap: () => onDontShow(!dontShow),
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Checkbox(
                    value: dontShow,
                    onChanged: (v) => onDontShow(v ?? false),
                    fillColor: WidgetStateProperty.resolveWith(
                      (s) => s.contains(WidgetState.selected)
                          ? AppColors.inkCard
                          : Colors.transparent,
                    ),
                    checkColor: AppColors.accent,
                    side: BorderSide(color: ink, width: 1.5),
                  ),
                  Text(
                    'Don\'t show this tour again',
                    style: OdysseyType.sans(15, color: ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
