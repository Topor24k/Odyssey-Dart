import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:odyssey_map/odyssey_map.dart'
    show JourneyTrailController, MapGalleryPage;

import '../data/app_store.dart';
import '../theme/odyssey_theme.dart';
import '../widgets/kit.dart';
import '../widgets/motion.dart';
import 'home/home_screen.dart';
import 'map/map_screen.dart';
import 'plans/plan_sheets.dart';
import 'routes.dart';
import 'schedule/schedule_screen.dart';

const _dockHeight = 64.0;
const _wide = 1024.0;

/// Space to leave at the bottom of a page so content clears the floating
/// dock (less on wide screens, where the dock is a sidebar).
double navClearance(BuildContext context) {
  if (MediaQuery.sizeOf(context).width >= _wide) return AppSpace.section;
  return _dockHeight + 16 + MediaQuery.paddingOf(context).bottom + 24;
}

/// Asks the floating dock to step aside on the Map tab (or come back), e.g.
/// while the map's directions panel needs the bottom of the screen.
class HideDockNotification extends Notification {
  const HideDockNotification(this.hidden);

  final bool hidden;
}

/// The signed-in app: Home and the Map, with a floating ink dock. Its lime
/// centre button fans out the three things you can make. On a tablet or
/// desktop the dock becomes a sidebar with every destination.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  final _store = AppStore.instance;
  late int _index = _store.tab.value.clamp(0, 1);

  /// The map is built the first time its tab opens, not at sign-in.
  late bool _mapOpened = _index == 1;
  bool _dockHidden = false;

  /// The map asked for the dock to step aside (its directions are open).
  bool _mapWantsDockAway = false;
  late final _fan = AnimationController(vsync: this, duration: AppMotion.enter);

  @override
  void initState() {
    super.initState();
    _store.tab.addListener(_onTab);
    _store.problem.addListener(_onProblem);
    _store.incoming.addListener(_onIncoming);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onProblem());
  }

  @override
  void dispose() {
    _store.tab.removeListener(_onTab);
    _store.problem.removeListener(_onProblem);
    _store.incoming.removeListener(_onIncoming);
    _fan.dispose();
    super.dispose();
  }

  /// Announces a notification as it arrives: "Hana reacted Love…".
  void _onIncoming() {
    final n = _store.incoming.value;
    if (n == null || !mounted) return;
    _store.incoming.value = null;
    HapticFeedback.lightImpact();
    final who = _store.person(n.actorId);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${who.firstName} ${n.describe()}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  /// Says when something couldn't load or save.
  void _onProblem() {
    final message = _store.problem.value;
    if (message == null || !mounted) return;
    _store.problem.value = null;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _onTab() {
    final i = _store.tab.value.clamp(0, 1);
    if (i == _index) return;
    setState(() {
      _index = i;
      if (i == 1) _mapOpened = true;
      _dockHidden = false;
    });
  }

  void _select(int i) {
    HapticFeedback.selectionClick();
    _store.tab.value = i;
  }

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final hide = switch (n.direction) {
      ScrollDirection.reverse => true,
      ScrollDirection.forward => false,
      _ => _dockHidden,
    };
    if (hide != _dockHidden) setState(() => _dockHidden = hide);
    return false;
  }

  void _toggleFan() {
    HapticFeedback.lightImpact();
    if (_fan.status == AnimationStatus.completed ||
        _fan.status == AnimationStatus.forward) {
      _fan.reverse();
    } else {
      _fan.forward();
    }
  }

  void _create(Future<void> Function() action) {
    _fan.reverse();
    action();
  }

  /// What the centre button makes. Stories start on the map itself: tap
  /// it where it happened.
  List<(IconData, String, Future<void> Function())> get _creations => [
    (Icons.route_outlined, 'Plan', () => showNewPlan(context)),
    (Icons.event_outlined, 'Schedule', () => showScheduleEditor(context)),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wide;
    // Both tabs stay alive so they keep their place, but the hidden one
    // stops its animations and each repaints in its own layer. The map
    // also stops loading tiles while hidden.
    final pages = IndexedStack(
      index: _index,
      children: [
        for (final (i, page) in [
          const HomeScreen(),
          _mapOpened ? MapScreen(active: _index == 1) : const SizedBox.shrink(),
        ].indexed)
          TickerMode(
            enabled: i == _index,
            child: RepaintBoundary(child: page),
          ),
      ],
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          (AppColors.isDark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: AppColors.background,
              ),
      child: Scaffold(
        body: wide
            ? Row(
                children: [
                  _Sidebar(
                    index: _index,
                    onSelect: _select,
                    creations: _creations,
                  ),
                  Expanded(child: pages),
                ],
              )
            : NotificationListener<HideDockNotification>(
                onNotification: (n) {
                  if (n.hidden != _mapWantsDockAway) {
                    setState(() => _mapWantsDockAway = n.hidden);
                  }
                  return true;
                },
                child: NotificationListener<UserScrollNotification>(
                  onNotification: _onScroll,
                  child: Stack(
                    children: [
                      pages,
                      // The fan's backdrop: a tint that fades in. (A live blur
                      // of the whole screen costs too much on most phones.)
                      AnimatedBuilder(
                        animation: _fan,
                        builder: (context, _) => _fan.value == 0
                            ? const SizedBox.shrink()
                            : Positioned.fill(
                                child: GestureDetector(
                                  onTap: _fan.reverse,
                                  child: ColoredBox(
                                    color: AppColors.background.withValues(
                                      alpha: 0.86 * _fan.value,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      _Fan(
                        controller: _fan,
                        creations: _creations,
                        onPick: _create,
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 16 + MediaQuery.paddingOf(context).bottom,
                        child: Center(
                          child: AnimatedBuilder(
                            animation: _fan,
                            builder: (context, child) => AnimatedSlide(
                              offset: Offset(
                                0,
                                (_dockHidden ||
                                            (_mapWantsDockAway &&
                                                _index == 1)) &&
                                        _fan.value == 0
                                    ? 2
                                    : 0,
                              ),
                              duration: AppMotion.enter,
                              curve: AppMotion.ease,
                              child: child,
                            ),
                            child: _Dock(
                              index: _index,
                              fan: _fan,
                              onSelect: _select,
                              onCreate: _toggleFan,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// The floating ink capsule: Home, Create, Map.
class _Dock extends StatelessWidget {
  const _Dock({
    required this.index,
    required this.fan,
    required this.onSelect,
    required this.onCreate,
  });

  final int index;
  final Animation<double> fan;
  final ValueChanged<int> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, IconData icon, IconData active, String label) =>
        Semantics(
          button: true,
          selected: i == index,
          label: label,
          excludeSemantics: true,
          child: Tooltip(
            message: label,
            child: Press(
              child: InkResponse(
                onTap: () => onSelect(i),
                radius: 28,
                child: SizedBox(
                  width: 64,
                  height: _dockHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.micro,
                        child: Icon(
                          i == index ? active : icon,
                          key: ValueKey(i == index),
                          size: 24,
                          color: i == index
                              ? AppColors.accent
                              : AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: AppMotion.enter,
                        curve: AppMotion.ease,
                        width: i == index ? 16 : 0,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
    return Container(
      height: _dockHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: ShapeDecoration(
        color: AppColors.inkCard,
        shape: const StadiumBorder(),
        shadows: AppShadow.e2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tab(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Create a plan or schedule item',
            excludeSemantics: true,
            child: Press(
              child: Material(
                color: AppColors.accent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onCreate,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: AnimatedBuilder(
                      animation: fan,
                      builder: (context, child) => Transform.rotate(
                        angle: fan.value * math.pi / 4,
                        child: child,
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: 28,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          tab(1, Icons.map_outlined, Icons.map_rounded, 'Map'),
        ],
      ),
    );
  }
}

/// Three quick actions that fan out above the create button.
class _Fan extends StatelessWidget {
  const _Fan({
    required this.controller,
    required this.creations,
    required this.onPick,
  });

  final AnimationController controller;
  final List<(IconData, String, Future<void> Function())> creations;
  final void Function(Future<void> Function()) onPick;

  @override
  Widget build(BuildContext context) {
    final bottom = 16 + MediaQuery.paddingOf(context).bottom + _dockHeight / 2;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (controller.value == 0) return const SizedBox.shrink();
        final width = MediaQuery.sizeOf(context).width;
        final reduce = AppMotion.reduced(context);
        return Stack(
          children: [
            for (var i = 0; i < creations.length; i++)
              Builder(
                builder: (context) {
                  // Spread across an arc from upper left to upper right.
                  // Spread evenly over the same arc, however many there are.
                  final n = creations.length;
                  final angle = n == 1
                      ? math.pi / 2
                      : math.pi * (0.82 - 0.64 * i / (n - 1));
                  final delay = i * 0.12;
                  final t = reduce
                      ? controller.value
                      : Curves.easeOutBack.transform(
                          ((controller.value - delay) / (1 - delay)).clamp(
                            0,
                            1,
                          ),
                        );
                  const radius = 112.0;
                  final dx = math.cos(angle) * radius * t;
                  final dy = math.sin(angle) * radius * t;
                  return Positioned(
                    left: width / 2 + dx - 40,
                    bottom: bottom + dy - 28,
                    child: Opacity(
                      opacity: t.clamp(0, 1),
                      child: _FanButton(
                        icon: creations[i].$1,
                        label: creations[i].$2,
                        onTap: () => onPick(creations[i].$3),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _FanButton extends StatelessWidget {
  const _FanButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'New $label',
      excludeSemantics: true,
      child: Press(
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 80,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.inkCard,
                    shape: BoxShape.circle,
                    boxShadow: AppShadow.e2,
                  ),
                  child: Icon(icon, color: AppColors.accent),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.surface,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    label,
                    style: OdysseyType.sans(13, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// On wide screens: every destination in a column, and the create actions
/// underneath.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.index,
    required this.onSelect,
    required this.creations,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final List<(IconData, String, Future<void> Function())> creations;

  @override
  Widget build(BuildContext context) {
    Widget item(
      IconData icon,
      String label,
      bool selected,
      VoidCallback onTap,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.accent : Colors.transparent,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Icon(
                    icon,
                    size: 20,
                    color: selected ? AppColors.onAccent : AppColors.onInkCard,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    label,
                    style: OdysseyType.sans(
                      15,
                      color: selected
                          ? AppColors.onAccent
                          : AppColors.onInkCard,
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
    return Container(
      width: 248,
      color: AppColors.inkCard,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 24,
        16,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wordmark(color: AppColors.onInkCard),
            ),
          ),
          item(Icons.home_rounded, 'Home', index == 0, () => onSelect(0)),
          item(Icons.map_rounded, 'Map', index == 1, () => onSelect(1)),
          item(
            Icons.photo_library_outlined,
            'Map Gallery',
            false,
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MapGalleryPage(journey: JourneyTrailController.shared),
              ),
            ),
          ),
          item(
            Icons.auto_stories_outlined,
            'Stories',
            false,
            () => openStories(context),
          ),
          item(Icons.route_outlined, 'Plans', false, () => openPlans(context)),
          item(
            Icons.calendar_today_outlined,
            'Schedule',
            false,
            () => openSchedule(context),
          ),
          item(
            Icons.insights_rounded,
            'Insights',
            false,
            () => openInsights(context),
          ),
          const Spacer(),
          for (final c in creations)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: c.$3,
                icon: Icon(c.$1, color: AppColors.accent),
                label: Text(
                  'New ${c.$2.toLowerCase()}',
                  style: OdysseyType.sans(
                    15,
                    color: AppColors.onInkCard,
                    weight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  side: BorderSide(color: AppColors.inkMuted),
                  shape: const StadiumBorder(),
                  alignment: Alignment.centerLeft,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
