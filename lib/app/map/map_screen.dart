import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart' show OdysseyMapScreen;

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../data/place_search.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/map_bits.dart';
import '../../widgets/motion.dart';
import '../../widgets/photo.dart';
import '../../widgets/place_search_bar.dart';
import '../../widgets/ui.dart';
import '../app_shell.dart';
import '../plans/plan_screen.dart' show showNewPlan;
import '../routes.dart';
import '../shared/pin_place_screen.dart' show PinnedPlace;
import '../stories/story_editor.dart';

/// One map everyone shares: stories pinned where they happened, and plans
/// drawn as routes. Show everyone's, just your friends', or just yours.
/// Pick one on the map or in the cards below; open it to read it in full.
///
/// The map itself comes from the odyssey_map package: its basemaps, search,
/// directions, gallery, trails and map tools sit around the top and right.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.active = true});

  /// Whether the Map tab is showing. A hidden map stops loading tiles.
  final bool active;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  /// Keeps fitted stories and plans clear of the search and controls at the
  /// top and the filters and cards at the bottom.
  static const _fitPadding = EdgeInsets.fromLTRB(32, 170, 80, 320);

  /// The cards strip, and the filter row above it.
  static const _cardHeight = 96.0;
  static const _filterHeight = 48.0;

  final _store = AppStore.instance;
  final _map = MapController();
  final _cards = PageController(viewportFraction: 0.86);
  int _mode = 0; // 0 stories, 1 plans
  int _who = 0; // 0 everyone, 1 friends, 2 yours
  int _index = 0;

  /// The map can only be moved once it's on screen.
  bool _mapReady = false;

  /// Directions are open: the cards and filters step aside for them.
  bool _routing = false;

  /// Placing a new story's pin, right here on the map.
  bool _pinning = false;
  LatLng? _pin;
  final _pinName = TextEditingController();

  /// Looking up the pin's place name; and whether it was typed instead.
  bool _naming = false;
  bool _nameTyped = false;
  int _nameTicket = 0;

  @override
  void initState() {
    super.initState();
    _store.mapFocus.addListener(_focusRequested);
    _store.pinRequested.addListener(_pinRequested);
    _pinName.addListener(_onPinNameChanged);
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A hidden map is taken down; it calls _onMapReady again when shown.
    if (!widget.active) _mapReady = false;
  }

  @override
  void dispose() {
    _store.mapFocus.removeListener(_focusRequested);
    _store.pinRequested.removeListener(_pinRequested);
    _pinName.dispose();
    _map.dispose();
    _cards.dispose();
    super.dispose();
  }

  void _onMapReady() {
    _mapReady = true;
    _focusRequested();
    _pinRequested();
  }

  // Pinning a new story ─────────────────────────────────────────────────

  /// Someone started a story (here, from Home, or from the dock).
  void _pinRequested() {
    if (!_store.pinRequested.value || !widget.active || !_mapReady) return;
    _store.pinRequested.value = false;
    _startPinning();
  }

  /// Drops a pin in the middle of what you're looking at, straight away.
  /// Tap anywhere to move it; the place name fills itself in.
  void _startPinning() {
    if (_pinning) return;
    HapticFeedback.lightImpact();
    setState(() {
      _pinning = true;
      _pin = insideSea(_map.camera.center);
      _nameTyped = false;
      _pinName.clear();
    });
    HideDockNotification(true).dispatch(context);
    _nameThePin();
  }

  void _movePin(LatLng point) {
    HapticFeedback.selectionClick();
    setState(() => _pin = point);
    if (!_nameTyped) _nameThePin();
  }

  /// A searched place: the pin goes there, named after it.
  void _pinFound(PlaceResult place) {
    setState(() {
      _pin = place.point;
      _nameTyped = true;
      _pinName.text = place.name;
    });
    _map.move(place.point, place.zoom);
  }

  Future<void> _nameThePin() async {
    final point = _pin;
    if (point == null) return;
    final ticket = ++_nameTicket;
    setState(() => _naming = true);
    final name = await PlaceSearch.nameAt(point);
    if (!mounted || ticket != _nameTicket || !_pinning) return;
    setState(() {
      _naming = false;
      if (!_nameTyped && name != null) {
        _pinName.text = name;
        _nameTyped = false;
      }
    });
  }

  void _onPinNameChanged() {
    if (mounted) setState(() {});
  }

  /// Leaves pinning; the map stays where it was.
  void _stopPinning() {
    _nameTicket++;
    setState(() {
      _pinning = false;
      _pin = null;
      _naming = false;
    });
    HideDockNotification(false).dispatch(context);
  }

  Future<void> _continueToWriting() async {
    final point = _pin;
    final name = _pinName.text.trim();
    if (point == null || name.isEmpty) return;
    _stopPinning();
    await writeStoryAt(context, PinnedPlace(point, name));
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
    // Wait until the map is showing; _onMapReady comes back here.
    if (!widget.active || !_mapReady) return;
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
    if (!_mapReady) return;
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

  /// Opens up a group of pins: zooms in until they stand apart.
  void _zoomInto(List<LatLng> points) {
    if (!_mapReady) return;
    final bounds = LatLngBounds.fromPoints(points);
    final close =
        (bounds.north - bounds.south).abs() < 0.02 &&
        (bounds.east - bounds.west).abs() < 0.02;
    if (close) {
      final c = _map.camera;
      _map.move(bounds.center, (c.zoom + 3).clamp(3, 16));
    } else {
      _map.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: _fitPadding, maxZoom: 16),
      );
    }
  }

  void _setWho(int who) {
    setState(() {
      _who = who;
      _index = 0;
    });
    if (_cards.hasClients) _cards.jumpToPage(0);
    if (_count > 0) _show(0);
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
        // The cards sit just above the floating dock, the filters just
        // above the cards, and the map's info button just above those.
        final cardBottom = navClearance(context) - 12;
        final infoBottom = cardBottom + _cardHeight + 8 + _filterHeight + 10;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_pinning) _stopPinning();
            },
          },
          child: Stack(
            children: [
              OdysseyMapScreen(
                mapController: _map,
                active: widget.active,
                chrome: !_pinning,
                onTap: _pinning ? _movePin : null,
                onMapReady: _onMapReady,
                onDirectionsChanged: (open) {
                  if (!mounted) return;
                  setState(() => _routing = open);
                  // The directions panel needs the bottom of the screen too.
                  HideDockNotification(open).dispatch(context);
                },
                theme: Theme.of(context),
                controlsTop: top + 12,
                attributionBottom: infoBottom,
                layers: [
                  if (selectedPlan != null && !_pinning)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [for (final s in selectedPlan.stops) s.point],
                          strokeWidth: 3.5,
                          color: AppColors.ink,
                        ),
                      ],
                    ),
                  if (_pinning)
                    ...[]
                  else if (_mode == 0)
                    _PinLayer(
                      items: [
                        for (var i = 0; i < stories.length; i++)
                          _PinItem(
                            index: i,
                            point: stories[i].point,
                            photo: stories[i].cover,
                            label: stories[i].place.split(',').first,
                            mine: stories[i].writerIds.contains('me'),
                            weight: _store.totalReactions(stories[i].id),
                            semantics: 'Story: ${stories[i].title}',
                          ),
                      ],
                      selected: stories.isEmpty ? null : index,
                      onSelect: (i) => _select(i, fromMap: true),
                      onZoomInto: _zoomInto,
                    )
                  else ...[
                    if (selectedPlan != null)
                      MarkerLayer(
                        markers: [
                          for (var i = 0; i < selectedPlan.stops.length; i++)
                            Marker(
                              point: selectedPlan.stops[i].point,
                              width: 30,
                              height: 30,
                              child: StopPin(number: i + 1),
                            ),
                        ],
                      ),
                    _PinLayer(
                      items: [
                        for (var i = 0; i < plans.length; i++)
                          if (i != index)
                            _PinItem(
                              index: i,
                              point: plans[i].stops.first.point,
                              photo: plans[i].cover,
                              label: plans[i].title,
                              mine: plans[i].authorId == 'me',
                              weight: _store.totalReactions(plans[i].id),
                              semantics: 'Plan: ${plans[i].title}',
                            ),
                      ],
                      selected: null,
                      onSelect: (i) => _select(i, fromMap: true),
                      onZoomInto: _zoomInto,
                    ),
                  ],
                  if (_pinning && _pin != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _pin!,
                          width: 56,
                          height: 56,
                          alignment: Alignment.topCenter,
                          child: _StoryPin(key: ValueKey(_pin)),
                        ),
                      ],
                    ),
                ],
              ),
              // A soft wash behind the status bar, so its icons read
              // over any part of the map. It fades out above the search.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: top + 10,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.6, 1],
                        colors: [
                          AppColors.background.withValues(alpha: 0.75),
                          AppColors.background.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Pin a story: the map's one main action, by the thumb.
              if (widget.active && !_routing && !_pinning)
                Positioned(
                  right: 16,
                  bottom: infoBottom - 4,
                  child: _PinStoryButton(onTap: _startPinning),
                ),
              if (_pinning) ...[
                Positioned(
                  left: 16,
                  right: 16,
                  top: top + 12,
                  child: _PinningTop(
                    near: () => _pin ?? _map.camera.center,
                    onFound: _pinFound,
                    onCancel: _stopPinning,
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: MediaQuery.paddingOf(context).bottom + 16,
                  child: _PinningCard(
                    name: _pinName,
                    naming: _naming,
                    onTyped: () => _nameTyped = true,
                    onCancel: _stopPinning,
                    onContinue: _continueToWriting,
                  ),
                ),
              ],
              // Stories or plans, and whose, right above the cards they
              // filter. Directions and pinning take this space instead.
              if (widget.active && !_routing && !_pinning)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: cardBottom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: _filterHeight,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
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
                                    width: 200,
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
                              const SizedBox(width: 8),
                              _WhoMenu(selected: _who, onChanged: _setWho),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: _cardHeight,
                        child: _count == 0
                            ? Align(
                                alignment: Alignment.bottomCenter,
                                child: _EmptyCard(
                                  mode: _mode,
                                  who: _who,
                                  onShowEveryone: () => _setWho(0),
                                  onPin: _startPinning,
                                  onPlan: () => showNewPlan(context),
                                ),
                              )
                            : PageView.builder(
                                controller: _cards,
                                itemCount: _count,
                                onPageChanged: _select,
                                itemBuilder: (context, i) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: _mode == 0
                                      ? _MapCard(
                                          photo: stories[i].cover,
                                          title: stories[i].title,
                                          line:
                                              '${stories[i].place} · '
                                              '${_store.person(stories[i].authorId).firstName}',
                                          kind: stories[i].categories.isEmpty
                                              ? 'Story'
                                              : 'Story · ${stories[i].categories.first.label}',
                                          onTap: () =>
                                              openStory(context, stories[i].id),
                                        )
                                      : _MapCard(
                                          photo: plans[i].cover,
                                          title: plans[i].title,
                                          line:
                                              '${plans[i].days.length} days · '
                                              '${plans[i].stops.length} stops · '
                                              '${plans[i].authorId == 'me' ? 'Yours' : _store.person(plans[i].authorId).firstName}',
                                          kind: 'Plan',
                                          onTap: () =>
                                              openPlan(context, plans[i].id),
                                        ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Whose posts the map shows: everyone's, your friends', or yours. One
/// chip that says which, and opens a short menu to change it.
class _WhoMenu extends StatelessWidget {
  const _WhoMenu({required this.selected, required this.onChanged});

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
      label: 'Whose posts to show: ${_labels[selected]}',
      child: PopupMenuButton<int>(
        tooltip: 'Whose posts to show',
        initialValue: selected,
        position: PopupMenuPosition.over,
        onSelected: (i) {
          if (i == selected) return;
          HapticFeedback.selectionClick();
          onChanged(i);
        },
        itemBuilder: (_) => [
          for (var i = 0; i < _labels.length; i++)
            PopupMenuItem(
              value: i,
              child: Row(
                children: [
                  Icon(_icons[i], size: 18, color: AppColors.ink),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_labels[i])),
                  if (i == selected)
                    Icon(Icons.check_rounded, size: 18, color: AppColors.ink),
                ],
              ),
            ),
        ],
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: AppColors.foreground,
            shape: const StadiumBorder(),
            shadows: AppShadow.e1,
          ),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_icons[selected], size: 16, color: AppColors.background),
                  const SizedBox(width: 6),
                  Text(
                    _labels[selected],
                    style: OdysseyType.sans(
                      13,
                      color: AppColors.background,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: AppColors.background,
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

/// What the cards strip shows when the filters leave nothing on the map:
/// a card that says why, and the one thing to do about it.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.mode,
    required this.who,
    required this.onShowEveryone,
    required this.onPin,
    required this.onPlan,
  });

  final int mode; // 0 stories, 1 plans
  final int who; // 0 everyone, 1 friends, 2 yours
  final VoidCallback onShowEveryone;
  final VoidCallback onPin;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final stories = mode == 0;
    final (title, line) = switch ((stories, who)) {
      (true, 1) => (
        'No stories from friends yet',
        'When friends post, their pins land here.',
      ),
      (true, 2) => (
        'You haven\'t pinned a story yet',
        'Pin a place and write about it.',
      ),
      (true, _) => (
        'No stories on the map yet',
        'Pin a place and be the first to share one.',
      ),
      (false, 1) => (
        'No plans from friends yet',
        'Trips your friends share show up here.',
      ),
      (false, 2) => (
        'No plans with stops yet',
        'Add stops to a plan to see its route here.',
      ),
      (false, _) => (
        'No plans on the map yet',
        'Plan a trip and add stops to draw its route.',
      ),
    };
    final (action, onAction) = who == 1
        ? ('Show everyone', onShowEveryone)
        : stories
        ? ('Pin a place', onPin)
        : ('Plan a trip', onPlan);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: Icon(
                stories ? Icons.photo_camera_back_rounded : Icons.route_rounded,
                color: AppColors.ink,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: OdysseyType.sans(
                      15,
                      color: AppColors.ink,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line,
                    style: OdysseyType.sans(13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.accent,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onAction,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Text(
                    action,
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
        ),
      ),
    );
  }
}

/// The lime "Pin a story" button: the map's one main action. A label as
/// well as the icon, so what it does is plain.
class _PinStoryButton extends StatelessWidget {
  const _PinStoryButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Pin a place and write a story',
      excludeSemantics: true,
      child: Press(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            shadows: AppShadow.e1,
          ),
          child: Material(
            color: AppColors.accent,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_location_alt_rounded,
                        color: AppColors.onAccent,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Pin a story',
                        style: OdysseyType.sans(
                          15,
                          color: AppColors.onAccent,
                          weight: FontWeight.w700,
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
    );
  }
}

/// While pinning: search for the place, or cancel.
class _PinningTop extends StatelessWidget {
  const _PinningTop({
    required this.near,
    required this.onFound,
    required this.onCancel,
  });

  final LatLng Function() near;
  final ValueChanged<PlaceResult> onFound;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: PlaceSearchBar(
            hint: 'Search, or tap the map',
            near: near,
            onSelected: onFound,
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Cancel pinning',
          child: Semantics(
            button: true,
            label: 'Cancel pinning',
            excludeSemantics: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: AppShadow.e1,
              ),
              child: Material(
                color: AppColors.card,
                shape: CircleBorder(side: BorderSide(color: AppColors.line)),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onCancel,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(Icons.close_rounded, color: AppColors.ink),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// While pinning: what to do, the place's name (found for you, and yours
/// to change), and the way on to writing.
class _PinningCard extends StatelessWidget {
  const _PinningCard({
    required this.name,
    required this.naming,
    required this.onTyped,
    required this.onCancel,
    required this.onContinue,
  });

  final TextEditingController name;
  final bool naming;
  final VoidCallback onTyped;
  final VoidCallback onCancel;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final ready = name.text.trim().isNotEmpty;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.touch_app_outlined, size: 18, color: AppColors.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tap the map to move the pin',
                  style: OdysseyType.sans(
                    14,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SoftField(
            controller: name,
            label: 'Name of the place',
            hint: 'e.g. Kayangan Lake, Coron',
            icon: Icons.place_outlined,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => onTyped(),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(
              naming
                  ? 'Finding the name of this place…'
                  : ready
                  ? 'Change the name if you like.'
                  : "Couldn't find a name here. Type one to continue.",
              key: ValueKey('$naming$ready'),
              style: OdysseyType.sans(12.5, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  kind: ButtonKind.secondary,
                  onPressed: onCancel,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: AppButton(
                  label: 'Continue to writing',
                  disabledLabel: naming
                      ? 'Finding the name…'
                      : 'Name the place',
                  onPressed: ready ? onContinue : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The new story's pin: it drops in where you tap.
class _StoryPin extends StatelessWidget {
  const _StoryPin({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: "Your new story's pin",
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, t, child) => Transform.translate(
          offset: Offset(0, (1 - t) * -28),
          child: Opacity(opacity: t.clamp(0, 1), child: child),
        ),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Icon(
              Icons.location_on_rounded,
              size: 56,
              color: AppColors.foreground,
              shadows: const [Shadow(color: Color(0x55000000), blurRadius: 8)],
            ),
            Positioned(
              top: 10,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One story or plan to pin on the map.
class _PinItem {
  const _PinItem({
    required this.index,
    required this.point,
    required this.photo,
    required this.label,
    required this.mine,
    required this.weight,
    required this.semantics,
  });

  /// Its place in the cards strip.
  final int index;
  final LatLng point;
  final Photo photo;
  final String label;
  final bool mine;

  /// How popular it is (reactions): the most popular leads its group.
  final int weight;
  final String semantics;
}

/// Photo pins that suit the zoom: small and gathered into one pin per area
/// when zoomed far out (the most popular story stands for the others, with
/// a count), then growing and separating, names and all, as the map zooms
/// in. The selected pin always stands on its own, full size.
class _PinLayer extends StatelessWidget {
  const _PinLayer({
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onZoomInto,
  });

  final List<_PinItem> items;

  /// The [_PinItem.index] of the selected pin, if any.
  final int? selected;
  final ValueChanged<int> onSelect;
  final ValueChanged<List<LatLng>> onZoomInto;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final zoom = camera.zoom;
    final size = zoom < 6 ? 30.0 : (zoom < 8.5 ? 38.0 : 46.0);
    final named = zoom >= 8.5;
    final chosen = items.where((p) => p.index == selected).firstOrNull;
    final groups = clusterPins(
      [
        for (final p in items)
          if (p.index != selected) p,
      ],
      point: (p) => p.point,
      weight: (p) => p.weight,
      crs: camera.crs,
      // Half zoom steps, so groups split as you zoom without flickering.
      zoom: (zoom * 2).floorToDouble() / 2,
      // Pins gather only when they'd overlap.
      radius: size + 10,
    );
    return MarkerLayer(
      markers: [
        for (final g in groups)
          _marker(g.first, size: size, named: named, group: g),
        // A little larger than the rest so it stands out, but it shrinks
        // with the zoom too, and is named only once there's room.
        if (chosen != null)
          _marker(
            chosen,
            size: size + 8 > 46 ? 46 : size + 8,
            named: zoom >= 7,
            group: [chosen],
            selected: true,
          ),
      ],
    );
  }

  Marker _marker(
    _PinItem p, {
    required double size,
    required bool named,
    required List<_PinItem> group,
    bool selected = false,
  }) {
    final width = named ? 150.0 : size + 16;
    final height = size + 12;
    final more = group.length - 1;
    return Marker(
      key: ValueKey('pin-${p.index}'),
      point: p.point,
      width: width,
      height: height,
      // Puts the dot under the photo exactly on the place.
      alignment: Alignment(1 - size / width, 1 - 2 * (size + 7.5) / height),
      child: _PhotoPin(
        photo: p.photo,
        label: named ? p.label : null,
        size: size,
        count: group.length,
        selected: selected,
        mine: p.mine,
        semantics: more == 0
            ? p.semantics
            : '${p.semantics}, and $more more here. Tap to zoom in.',
        onTap: more == 0
            ? () => onSelect(p.index)
            : () => onZoomInto([for (final q in group) q.point]),
      ),
    );
  }
}

/// A round photo on the map with a dot on the exact spot, a name when
/// there's room, and a count when it stands for several.
class _PhotoPin extends StatelessWidget {
  const _PhotoPin({
    required this.photo,
    required this.label,
    required this.size,
    required this.count,
    required this.selected,
    required this.mine,
    required this.semantics,
    required this.onTap,
  });

  final Photo photo;
  final String? label;
  final double size;
  final int count;
  final bool selected;
  final bool mine;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = size < 34 ? 2.0 : 3.0;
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
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: selected
                                ? AppColors.accent
                                : (mine ? AppColors.ink : Colors.white),
                            width: border,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipOval(child: PhotoImage(photo, width: size)),
                      ),
                      if (count > 1)
                        Positioned(
                          right: -8,
                          top: -5,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            height: 20,
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.inkCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              '$count',
                              style: OdysseyType.sans(
                                11,
                                color: AppColors.onInkCard,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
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
            if (label != null)
              Flexible(
                child: Padding(
                  padding: EdgeInsets.only(left: 4, top: size),
                  child: Text(
                    label!,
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
