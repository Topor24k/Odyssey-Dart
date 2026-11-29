import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/auth_screen.dart';
import '../auth/auth_widgets.dart';
import '../data/intro_prefs.dart';
import '../data/models.dart';
import '../theme/odyssey_theme.dart';
import '../widgets/kit.dart';
import '../widgets/logo.dart';
import '../widgets/map_bits.dart';
import '../widgets/motion.dart';
import '../widgets/photo.dart';
import '../widgets/ui.dart';
import 'splash_screen.dart';

class _Page {
  const _Page(this.title, this.body);

  final String title;
  final String body;
}

const _pages = [
  _Page(
    'Welcome to Odyssey',
    'A travel journal for Southeast Asia: pin the places, write the '
        'stories, plan the next trip.',
  ),
  _Page(
    'Write it like an article',
    'Photos between paragraphs, bold and italic where you want them, and '
        'a friend as co-writer.',
  ),
  _Page(
    'Plan the days. Post after.',
    'Pin each stop, write each day up while it\'s fresh, then share the '
        'whole route.',
  ),
];

/// The welcome tour, shown when the app opens and before log in: three
/// swipeable pages of what Odyssey is for, then log in or sign up. Skip
/// goes straight to log in; the last page can turn the tour off.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  final _pager = PageController();

  /// A slow, endless drift for the illustrations' floating pieces.
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );

  /// The first illustration's pieces settle in once, as the logo lands.
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  int _page = 0;
  bool _dontShow = false;

  bool get _last => _page == _pages.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppMotion.reduced(context)) {
        _entrance.value = 1;
      } else {
        Future.delayed(const Duration(milliseconds: 280), () {
          if (mounted) _entrance.forward();
        });
        _float.repeat();
      }
    });
  }

  @override
  void dispose() {
    _pager.dispose();
    _float.dispose();
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _open(AuthMode mode) async {
    HapticFeedback.selectionClick();
    if (_dontShow) await IntroPrefs.hideForGood();
    if (!mounted) return;
    Navigator.of(context).push(softRoute((_) => AuthScreen(initialMode: mode)));
  }

  void _goTo(int i) {
    if (AppMotion.reduced(context)) {
      _pager.jumpToPage(i);
    } else {
      _pager.animateToPage(
        i,
        duration: const Duration(milliseconds: 460),
        curve: AppMotion.ease,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pageBars(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.screen, 8, 8, 0),
                child: Row(
                  children: [
                    const Hero(
                      tag: logoHeroTag,
                      child: SizedBox(
                        height: 30,
                        child: FittedBox(child: OdysseyLogo(height: 64)),
                      ),
                    ),
                    const Spacer(),
                    _Hideable(
                      shown: !_last,
                      child: TextButton(
                        onPressed: () => _open(AuthMode.signIn),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(64, 48),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          'Skip',
                          style: OdysseyType.sans(
                            15,
                            color: AppColors.foreground,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pager,
                  itemCount: _pages.length,
                  onPageChanged: (i) {
                    HapticFeedback.selectionClick();
                    setState(() => _page = i);
                  },
                  itemBuilder: (context, i) => _WelcomePage(
                    index: i,
                    page: _pages[i],
                    motion: Listenable.merge([_pager, _float, _entrance]),
                    offset: () => _offset(i),
                    float: _float,
                    entrance: _entrance,
                  ),
                ),
              ),
              _Dots(pager: _pager, count: _pages.length, onTap: _goTo),
              _Hideable(
                shown: _last,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.screen,
                  ),
                  child: Center(
                    child: IntrinsicWidth(
                      child: TickBox(
                        value: _dontShow,
                        onChanged: (v) => setState(() => _dontShow = v),
                        label: 'Don\'t show this when Odyssey opens',
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  12,
                  AppSpace.screen,
                  0,
                ),
                child: Reveal(
                  index: 4,
                  child: AppButton(
                    label: 'Access your account',
                    // Ink on the light page, as in a print poster; lime on
                    // the dark page, where ink would sink into it.
                    kind: AppColors.isDark
                        ? ButtonKind.primary
                        : ButtonKind.ink,
                    onPressed: () => _open(AuthMode.signIn),
                  ),
                ),
              ),
              Reveal(
                index: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Don\'t have an account?',
                      style: OdysseyType.sans(15, color: AppColors.muted),
                    ),
                    TextButton(
                      onPressed: () => _open(AuthMode.signUp),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: Text(
                        'Sign up',
                        style: OdysseyType.sans(
                          15,
                          color: AppColors.foreground,
                          weight: FontWeight.w700,
                        ).copyWith(decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  /// How far page [i] is from the middle of the screen, in pages.
  double _offset(int i) {
    if (!_pager.hasClients || !_pager.position.haveDimensions) {
      return (i - _page).toDouble();
    }
    return i - (_pager.page ?? _page.toDouble());
  }
}

/// Fades in and out without moving the layout, and drops out of touch and
/// screen readers while hidden.
class _Hideable extends StatelessWidget {
  const _Hideable({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: AppMotion.enter,
          curve: AppMotion.ease,
          child: child,
        ),
      ),
    );
  }
}

/// One page: its illustration, then the title and a line about it.
class _WelcomePage extends StatelessWidget {
  const _WelcomePage({
    required this.index,
    required this.page,
    required this.motion,
    required this.offset,
    required this.float,
    required this.entrance,
  });

  final int index;
  final _Page page;
  final Listenable motion;
  final double Function() offset;
  final Animation<double> float;
  final Animation<double> entrance;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: FittedBox(
              child: SizedBox(
                width: 320,
                height: 300,
                child: AnimatedBuilder(
                  animation: motion,
                  builder: (context, _) {
                    final scene = _SceneState(
                      d: offset(),
                      float: float.value,
                      entrance: index == 0 ? entrance.value : 1,
                    );
                    return switch (index) {
                      0 => _MapScene(scene),
                      1 => _ArticleScene(scene),
                      _ => _PlanScene(scene),
                    };
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        AnimatedBuilder(
          animation: motion,
          builder: (context, child) {
            final d = offset();
            return Opacity(
              opacity: (1 - d.abs() * 1.4).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(d * 60, 0),
                child: child,
              ),
            );
          },
          child: Reveal(
            index: 2,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 128),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    Text(
                      page.title,
                      textAlign: TextAlign.center,
                      style: OdysseyType.display(32, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      page.body,
                      textAlign: TextAlign.center,
                      style: OdysseyType.sans(
                        15,
                        color: AppColors.body,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Where an illustration is in its motion: [d] is how far its page is from
/// centre (for parallax), [float] the endless drift, [entrance] 0 → 1 as its
/// pieces first settle in.
class _SceneState {
  const _SceneState({
    required this.d,
    required this.float,
    required this.entrance,
  });

  final double d;
  final double float;
  final double entrance;

  /// Places a piece of the illustration. Deeper pieces ([depth] near 1)
  /// slide further as the page moves, so the scene has layers; [bob] makes
  /// it float; [order] staggers its entrance.
  Widget piece({
    required double left,
    required double top,
    required double depth,
    required int order,
    required Widget child,
    double bob = 0,
    double phase = 0,
    double turn = 0,
  }) {
    final start = (order * 0.1).clamp(0.0, 0.6);
    final e = Interval(
      start,
      start + 0.45,
      curve: Curves.easeOutBack,
    ).transform(entrance.clamp(0.0, 1.0));
    final y = math.sin((float + phase) * 2 * math.pi) * bob;
    return Positioned(
      left: left,
      top: top,
      child: Opacity(
        opacity: (Interval(start, start + 0.25).transform(entrance))
            .clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(d * 150 * depth, y + (1 - e) * 24),
          child: Transform.rotate(
            angle: turn,
            child: Transform.scale(scale: 0.86 + 0.14 * e, child: child),
          ),
        ),
      ),
    );
  }
}

/// A small floating label: an icon in a circle and a line or two of text.
class _Chip extends StatelessWidget {
  const _Chip({required this.leading, required this.label, this.detail});

  final Widget leading;
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
      decoration: ShapeDecoration(
        color: AppColors.surface,
        shape: const StadiumBorder(),
        shadows: AppShadow.e1,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: OdysseyType.sans(
                  13,
                  color: AppColors.foreground,
                  weight: FontWeight.w700,
                ),
              ),
              if (detail != null)
                Text(
                  detail!,
                  style: OdysseyType.sans(12, color: AppColors.muted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _limeDot(IconData icon, {double size = 30}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
  child: Icon(icon, size: size * 0.55, color: AppColors.onAccent),
);

/// A rounded photo with a soft shadow.
Widget _photo(Photo photo, double w, double h, {double radius = 18}) =>
    DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppShadow.e1,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: w,
          height: h,
          child: PhotoImage(photo, width: w),
        ),
      ),
    );

/// A face for the illustrations: initials only, no real account.
Person _person(String name) => Person(
  id: name,
  name: name,
  handle: '',
  base: '',
  bio: '',
  tint: Person.tintFor(name),
  style: '',
);

// Page 1: a story pinned to the map ─────────────────────────────────────

class _MapScene extends StatelessWidget {
  const _MapScene(this.s);

  final _SceneState s;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        s.piece(
          left: 16,
          top: 44,
          depth: 0.25,
          order: 0,
          child: Container(
            width: 288,
            height: 216,
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(AppRadius.hero),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.hero),
              child: CustomPaint(painter: _MapSketch(progress: s.entrance)),
            ),
          ),
        ),
        // The pin: a story's cover photo, dropped where it happened.
        s.piece(
          left: 158,
          top: 6,
          depth: 0.55,
          order: 2,
          bob: 5,
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                  boxShadow: AppShadow.e2,
                ),
                child: ClipOval(
                  child: PhotoImage(Photos.maPiLengRidge, width: 80),
                ),
              ),
              CustomPaint(
                size: const Size(18, 14),
                painter: _PinTip(AppColors.accent),
              ),
            ],
          ),
        ),
        s.piece(
          left: 2,
          top: 222,
          depth: 0.9,
          order: 3,
          bob: 3,
          phase: 0.35,
          child: _Chip(
            leading: _limeDot(Icons.place_rounded),
            label: 'Mã Pí Lèng Pass',
            detail: 'Hà Giang, Vietnam',
          ),
        ),
        s.piece(
          left: 254,
          top: 196,
          depth: 1.1,
          order: 4,
          bob: 4,
          phase: 0.65,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: AppShadow.e1,
            ),
            child: _limeDot(Icons.add_location_alt_rounded, size: 52),
          ),
        ),
      ],
    );
  }
}

/// Roads, a river and a dashed route on the little map, drawn in as the
/// page first appears.
class _MapSketch extends CustomPainter {
  _MapSketch({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = AppColors.surface
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final river = Path()
      ..moveTo(-10, 60)
      ..cubicTo(80, 40, 120, 150, 300, 120);
    canvas.drawPath(
      river,
      road
        ..strokeWidth = 18
        ..color = AppColors.background.withValues(alpha: 0.9),
    );
    road.color = AppColors.surface;
    for (final p in [
      Path()
        ..moveTo(40, -10)
        ..cubicTo(60, 80, 30, 150, 70, 230),
      Path()
        ..moveTo(-10, 170)
        ..cubicTo(90, 180, 200, 160, 300, 196),
      Path()
        ..moveTo(210, -10)
        ..cubicTo(190, 70, 250, 120, 230, 230),
    ]) {
      canvas.drawPath(p, road..strokeWidth = 7);
    }
    // The trip so far: from the bottom left up to the pin.
    final route = Path()
      ..moveTo(36, 196)
      ..cubicTo(90, 150, 120, 200, 150, 140)
      ..cubicTo(170, 100, 170, 90, 190, 76);
    final t = Curves.easeInOut.transform(
      ((progress - 0.15) / 0.6).clamp(0.0, 1.0),
    );
    final dash = Paint()
      ..color = AppColors.foreground
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final PathMetric m in route.computeMetrics()) {
      final end = m.length * t;
      for (var at = 0.0; at < end; at += 12) {
        canvas.drawPath(m.extractPath(at, math.min(at + 6, end)), dash);
      }
    }
    canvas.drawCircle(
      const Offset(36, 196),
      6,
      Paint()..color = AppColors.foreground,
    );
    canvas.drawCircle(
      const Offset(36, 196),
      2.6,
      Paint()..color = AppColors.surface2,
    );
  }

  @override
  bool shouldRepaint(_MapSketch old) => old.progress != progress;
}

class _PinTip extends CustomPainter {
  _PinTip(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PinTip old) => old.color != color;
}

// Page 2: a story written like an article ─────────────────────────────────

class _ArticleScene extends StatelessWidget {
  const _ArticleScene(this.s);

  final _SceneState s;

  @override
  Widget build(BuildContext context) {
    Widget bar(double w) => Container(
      width: w,
      height: 7,
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        s.piece(
          left: 18,
          top: 40,
          depth: 0.2,
          order: 0,
          turn: -0.12,
          child: _photo(Photos.hoiAnLanterns, 140, 190, radius: 22),
        ),
        s.piece(
          left: 104,
          top: 16,
          depth: 0.5,
          order: 1,
          bob: 3,
          turn: 0.05,
          child: Container(
            width: 192,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              boxShadow: AppShadow.e2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _photo(Photos.haGiangFog, 172, 86, radius: 14),
                const SizedBox(height: 10),
                Text(
                  'The fog does not lift',
                  style: OdysseyType.display(17, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                bar(160),
                bar(170),
                bar(120),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _photo(Photos.nhoQueGorge, 64, 44, radius: 10),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(children: [bar(90), bar(70), bar(80)]),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        // Bold and italic, and photos anywhere.
        s.piece(
          left: 28,
          top: 236,
          depth: 1,
          order: 3,
          bob: 4,
          phase: 0.4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: ShapeDecoration(
              color: AppColors.inkCard,
              shape: const StadiumBorder(),
              shadows: AppShadow.e1,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (label, style) in [
                  ('B', FontStyle.normal),
                  ('I', FontStyle.italic),
                ])
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: Text(
                        label,
                        style: OdysseyType.sans(
                          17,
                          color: AppColors.onInkCard,
                          weight: FontWeight.w800,
                        ).copyWith(fontStyle: style),
                      ),
                    ),
                  ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 20,
                    color: AppColors.onInkCard,
                  ),
                ),
              ],
            ),
          ),
        ),
        s.piece(
          left: 206,
          top: 254,
          depth: 0.8,
          order: 4,
          bob: 3,
          phase: 0.75,
          child: _Chip(
            leading: AvatarStack([
              _person('Mai Thao'),
              _person('Hana Ito'),
            ], size: 26),
            label: 'With Hana',
          ),
        ),
      ],
    );
  }
}

// Page 3: a trip planned day by day ───────────────────────────────────────

class _PlanScene extends StatelessWidget {
  const _PlanScene(this.s);

  final _SceneState s;

  @override
  Widget build(BuildContext context) {
    Widget stop(int n, String time, String name) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: 24, height: 24, child: StopPin(number: n)),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            child: Text(
              time,
              style: OdysseyType.sans(12, color: AppColors.muted),
            ),
          ),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OdysseyType.sans(13, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        s.piece(
          left: 66,
          top: 16,
          depth: 0.2,
          order: 0,
          turn: 0.07,
          child: Container(
            width: 220,
            height: 150,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
            ),
            alignment: Alignment.topLeft,
            child: Text(
              'Day 2',
              style: OdysseyType.display(17, weight: FontWeight.w700),
            ),
          ),
        ),
        s.piece(
          left: 30,
          top: 58,
          depth: 0.5,
          order: 1,
          bob: 3,
          child: Container(
            width: 252,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              boxShadow: AppShadow.e2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'Day 1',
                      style: OdysseyType.display(20, weight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Sat · Hà Nội',
                      style: OdysseyType.sans(13, color: AppColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                stop(1, '8:00', 'Temple of Literature'),
                stop(2, '12:30', 'Bún chả, Hàng Mành'),
                stop(3, '19:00', 'Hoàn Kiếm Lake'),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.accent,
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_note_rounded,
                        size: 18,
                        color: AppColors.onAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Write up Day 1',
                        style: OdysseyType.sans(
                          13,
                          color: AppColors.onAccent,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        s.piece(
          left: 186,
          top: 0,
          depth: 1,
          order: 3,
          bob: 4,
          phase: 0.3,
          child: _Chip(
            leading: _limeDot(Icons.flag_rounded),
            label: 'Want to go',
            detail: '24 travellers',
          ),
        ),
        s.piece(
          left: 8,
          top: 252,
          depth: 0.85,
          order: 4,
          bob: 3,
          phase: 0.6,
          child: _Chip(
            leading: AvatarStack([
              _person('Niran W'),
              _person('Lea F'),
              _person('Hana Ito'),
            ], size: 26),
            label: '3 friends copied it',
          ),
        ),
      ],
    );
  }
}

/// Page dots: the current one stretches into a bar. Tap one to go there.
class _Dots extends StatelessWidget {
  const _Dots({required this.pager, required this.count, required this.onTap});

  final PageController pager;
  final int count;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pager,
      builder: (context, _) {
        final page = pager.hasClients && pager.position.haveDimensions
            ? pager.page ?? 0
            : 0.0;
        return Semantics(
          label: 'Page ${page.round() + 1} of $count',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 14,
                    ),
                    child: Builder(
                      builder: (context) {
                        final t = (1 - (page - i).abs()).clamp(0.0, 1.0);
                        return Container(
                          width: 8 + 18 * t,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              AppColors.input,
                              AppColors.foreground,
                              t,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
