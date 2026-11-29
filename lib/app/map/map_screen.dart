import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/map_bits.dart';
import '../../widgets/motion.dart';
import '../../widgets/photo.dart';
import '../../widgets/ui.dart';
import '../app_shell.dart';
import '../routes.dart';
import '../stories/story_editor.dart';

/// One map everyone shares: stories pinned where they happened, and plans
/// drawn as routes. Show everyone's, just your friends', or just yours.
/// Pick one on the map or in the cards below; open it to read it in full.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _fitPadding = EdgeInsets.fromLTRB(32, 120, 88, 220);

  final _store = AppStore.instance;
  final _map = MapController();
  final _cards = PageController(viewportFraction: 0.86);
  int _mode = 0; // 0 stories, 1 plans
  int _who = 0; // 0 everyone, 1 friends, 2 yours
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _store.mapFocus.addListener(_focusRequested);
  }

  @override
  void dispose() {
    _store.mapFocus.removeListener(_focusRequested);
    _map.dispose();
    _cards.dispose();
    super.dispose();
  }

  /// Whether a post by these people passes the Everyone / Friends / Yours
  /// filter.
  bool _shows(Iterable<String> people) => switch (_who) {
    1 => people.any(_store.isFriend),
    2 => people.contains('me'),
    _ => true,
  };

  List<Story> get _stories =>
      _store.publishedStories.where((s) => _shows(s.writerIds)).toList();

  /// Posted plans, and your own plans with at least one stop.
  List<TripPlan> get _plans =>
      [..._store.postedPlans, ..._store.myPlans.where((p) => !p.posted)]
          .where(
            (p) =>
                p.stops.isNotEmpty && _shows([p.authorId, ...p.companionIds]),
          )
          .toList();

  int get _count => _mode == 0 ? _stories.length : _plans.length;

  void _focusRequested() {
    final id = _store.mapFocus.value;
    if (id == null) return;
    _store.mapFocus.value = null;
    // Something hidden by the filter? Show everyone's again to find it.
    if (!_stories.any((x) => x.id == id) && !_plans.any((x) => x.id == id)) {
      _who = 0;
    }
    final s = _stories.indexWhere((x) => x.id == id);
    final p = _plans.indexWhere((x) => x.id == id);
    final mode = s >= 0 ? 0 : (p >= 0 ? 1 : -1);
    if (mode < 0) return;
    setState(() {
      _mode = mode;
      _index = mode == 0 ? s : p;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_cards.hasClients) _cards.jumpToPage(_index);
      _show(_index);
    });
  }

  void _select(int i, {bool fromMap = false}) {
    if (i < 0 || i >= _count) return;
    setState(() => _index = i);
    _show(i);
    if (fromMap && _cards.hasClients) {
      _cards.animateToPage(
        i,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _show(int i) {
    if (_mode == 0) {
      _map.move(_stories[i].point, 7);
    } else {
      final points = [for (final s in _plans[i].stops) s.point];
      if (points.length == 1) {
        _map.move(points.first, 10);
      } else {
        _map.fitCamera(
          CameraFit.coordinates(
            coordinates: points,
            padding: _fitPadding,
            maxZoom: 11,
          ),
        );
      }
    }
  }

  void _setMode(int mode) {
    setState(() {
      _mode = mode;
      _index = 0;
    });
    if (_cards.hasClients) _cards.jumpToPage(0);
    if (_count > 0) _show(0);
  }

  void _setWho(int who) {
    setState(() {
      _who = who;
      _index = 0;
    });
    if (_cards.hasClients) _cards.jumpToPage(0);
    if (_count > 0) _show(0);
  }

  String get _emptyLine {
    final whose = const ['', ' from friends', ' of yours'][_who];
    return _mode == 0
        ? 'No stories$whose yet.'
        : 'No plans$whose with stops yet.';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final stories = _stories;
        final plans = _plans;
        final index = _index.clamp(0, (_count - 1).clamp(0, 1 << 20));
        final selectedPlan = _mode == 1 && plans.isNotEmpty
            ? plans[index]
            : null;
        final top = MediaQuery.paddingOf(context).top;
        // The cards sit just above the floating dock.
        final cardBottom = navClearance(context) - 12;
        return Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCameraFit: CameraFit.bounds(
                  bounds: seaRegion,
                  padding: _fitPadding,
                ),
                // Where the map sits until it knows its size and can fit.
                initialCenter: seaRegion.center,
                minZoom: 3,
                maxZoom: 17,
                cameraConstraint: seaConstraint,
                backgroundColor: mapWater,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                const PosterTiles(),
                if (selectedPlan != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [for (final s in selectedPlan.stops) s.point],
                        strokeWidth: 3.5,
                        color: AppColors.ink,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: _mode == 0
                      ? [
                          for (var i = 0; i < stories.length; i++)
                            Marker(
                              point: stories[i].point,
                              width: 140,
                              height: 64,
                              alignment: const Alignment(0.62, -0.7),
                              child: _PhotoPin(
                                photo: stories[i].cover,
                                label: stories[i].place.split(',').first,
                                selected: i == index,
                                mine: stories[i].writerIds.contains('me'),
                                semantics: 'Story: ${stories[i].title}',
                                onTap: () => _select(i, fromMap: true),
                              ),
                            ),
                        ]
                      : [
                          if (selectedPlan != null)
                            for (var i = 0; i < selectedPlan.stops.length; i++)
                              Marker(
                                point: selectedPlan.stops[i].point,
                                width: 30,
                                height: 30,
                                child: StopPin(number: i + 1),
                              ),
                          for (var i = 0; i < plans.length; i++)
                            if (i != index)
                              Marker(
                                point: plans[i].stops.first.point,
                                width: 140,
                                height: 64,
                                alignment: const Alignment(0.62, -0.7),
                                child: _PhotoPin(
                                  photo: plans[i].cover,
                                  label: plans[i].title,
                                  selected: false,
                                  mine: plans[i].authorId == 'me',
                                  semantics: 'Plan: ${plans[i].title}',
                                  onTap: () => _select(i, fromMap: true),
                                ),
                              ),
                        ],
                ),
              ],
            ),
            // A soft wash behind the status bar, so its icons read
            // over any part of the map.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: top + 32,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.background.withValues(alpha: 0.75),
                        AppColors.background.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Filters: stories or plans, then whose.
            Positioned(
              left: 16,
              top: top + 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    container: true,
                    label: 'Show on the map',
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        shadows: AppShadow.e1,
                      ),
                      child: SizedBox(
                        width: 240,
                        child: SegmentedControl(
                          options: [
                            'Stories · ${stories.length}',
                            'Plans · ${plans.length}',
                          ],
                          selected: _mode,
                          onChanged: _setMode,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _WhoChips(selected: _who, onChanged: _setWho),
                ],
              ),
            ),
            // Pin a place, then the map controls under it.
            Positioned(
              right: 16,
              top: top + 12,
              child: Column(
                children: [
                  _PinButton(onTap: () => startStory(context)),
                  const SizedBox(height: 12),
                  MapZoomControls(
                    map: _map,
                    onFit: () => _map.fitCamera(
                      CameraFit.bounds(bounds: seaRegion, padding: _fitPadding),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 16,
              bottom: cardBottom + 96 + 8,
              child: const MapCredit(),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: cardBottom,
              height: 96,
              child: _count == 0
                  ? Center(
                      child: Text(
                        _emptyLine,
                        style: OdysseyType.sans(15, color: AppColors.ink),
                      ),
                    )
                  : PageView.builder(
                      controller: _cards,
                      itemCount: _count,
                      onPageChanged: _select,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _mode == 0
                            ? _MapCard(
                                photo: stories[i].cover,
                                title: stories[i].title,
                                line:
                                    '${stories[i].place} · '
                                    '${_store.person(stories[i].authorId).firstName}',
                                kind: 'Story',
                                onTap: () => openStory(context, stories[i].id),
                              )
                            : _MapCard(
                                photo: plans[i].cover,
                                title: plans[i].title,
                                line:
                                    '${plans[i].days.length} days · '
                                    '${plans[i].stops.length} stops · '
                                    '${plans[i].authorId == 'me' ? 'Yours' : _store.person(plans[i].authorId).firstName}',
                                kind: 'Plan',
                                onTap: () => openPlan(context, plans[i].id),
                              ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Whose posts the map shows: everyone's, your friends', or yours.
class _WhoChips extends StatelessWidget {
  const _WhoChips({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  static const _labels = ['Everyone', 'Friends', 'Yours'];
  static const _icons = [
    Icons.public_rounded,
    Icons.group_rounded,
    Icons.person_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Whose posts to show',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                button: true,
                selected: i == selected,
                child: Material(
                  color: i == selected ? AppColors.inkCard : AppColors.card,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: i == selected ? AppColors.inkCard : AppColors.line,
                    ),
                  ),
                  elevation: 1,
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: i == selected
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            onChanged(i);
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _icons[i],
                            size: 16,
                            color: i == selected
                                ? AppColors.onInkCard
                                : AppColors.ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _labels[i],
                            style: OdysseyType.sans(
                              13,
                              color: i == selected
                                  ? AppColors.onInkCard
                                  : AppColors.ink,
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
        ],
      ),
    );
  }
}

/// The lime "pin a place" button: the start of every story.
class _PinButton extends StatelessWidget {
  const _PinButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Pin a place and write about it',
      child: Semantics(
        button: true,
        label: 'Pin a place and write a story',
        excludeSemantics: true,
        child: Press(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: AppShadow.e1,
            ),
            child: Material(
              color: AppColors.accent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(
                    Icons.add_location_alt_rounded,
                    color: AppColors.onAccent,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round photo on the map with a dot on the exact spot and a name.
class _PhotoPin extends StatelessWidget {
  const _PhotoPin({
    required this.photo,
    required this.label,
    required this.selected,
    required this.mine,
    required this.semantics,
    required this.onTap,
  });

  final Photo photo;
  final String label;
  final bool selected;
  final bool mine;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                AnimatedScale(
                  scale: selected ? 1.15 : 1,
                  alignment: Alignment.bottomCenter,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: selected
                            ? AppColors.accent
                            : (mine ? AppColors.ink : Colors.white),
                        width: 3,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipOval(child: PhotoImage(photo, width: 48)),
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.inkCard,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ],
            ),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 4, top: 48),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      OdysseyType.sans(
                        12,
                        color: AppColors.ink,
                        weight: FontWeight.w700,
                      ).copyWith(
                        // A halo in the page colour keeps the name
                        // readable over any tile, light or dark.
                        shadows: [
                          Shadow(color: AppColors.background, blurRadius: 4),
                          Shadow(color: AppColors.background, blurRadius: 8),
                        ],
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({
    required this.photo,
    required this.title,
    required this.line,
    required this.kind,
    required this.onTap,
  });

  final Photo photo;
  final String title;
  final String line;
  final String kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 72,
              height: 72,
              child: PhotoImage(photo, width: 72),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  kind,
                  style: OdysseyType.sans(
                    12,
                    color: AppColors.sageInk,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.display(
                    19,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Text(
            'Open',
            style: OdysseyType.sans(
              14,
              color: AppColors.ink,
              weight: FontWeight.w700,
            ),
          ),
          Icon(Icons.chevron_right, color: AppColors.ink),
        ],
      ),
    );
  }
}
