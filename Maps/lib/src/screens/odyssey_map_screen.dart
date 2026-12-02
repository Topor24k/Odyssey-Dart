import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../layers/offline_map_theme.dart';
import '../models/map_pin.dart';
import '../models/sea_region.dart';
import '../services/map_drawing.dart';
import '../services/offline_map_data.dart';
import '../services/pin_repository.dart';
import '../services/sea_camera_constraint.dart';
import '../widgets/map_pin_actions.dart';
import '../widgets/offline_map_surface.dart';
import '../services/route_planner.dart';
import '../routing/routing_provider.dart';
import '../gallery/gallery_photo.dart';

/// Local SEA basemap, offline place search and device-local saved pins.
class OdysseyMapScreen extends StatefulWidget {
  const OdysseyMapScreen({
    super.key,
    this.active = true,
    this.theme,
    this.mapController,
    this.layers = const [],
    this.controlsTop = 16,
    this.attributionBottom = 16,
    this.onMapReady,
    this.assetBundle,
    this.pinRepository,
    this.onDirectionsChanged,
    this.initialDestination,
    this.initialOrigin,
    this.routingProvider,
    this.galleryRepository,
    this.chrome = true,
    this.onTap,
    this.onEmptyTap,
    this.onSearchActive,
    this.onPinHere,
  });

  /// Whether search and actions show over the map.
  final bool chrome;

  /// When set, every tap on the map goes here instead (e.g. while the
  /// host moves a new story's pin).
  final ValueChanged<LatLng>? onTap;

  /// A tap on the map when nothing is open to close: the host's turn
  /// (Odyssey pins a story there).
  final ValueChanged<LatLng>? onEmptyTap;

  /// Told when search results start or stop showing.
  final ValueChanged<bool>? onSearchActive;

  /// When set, a searched place's card offers to pin a story there.
  final void Function(LatLng point, String name)? onPinHere;
  final RouteEndpoint? initialDestination, initialOrigin;
  final RoutingProvider? routingProvider;
  final GalleryPhotoRepository? galleryRepository;
  final bool active;
  final ThemeData? theme;
  final MapController? mapController;
  final List<Widget> layers;
  final double controlsTop;
  final double attributionBottom;
  final VoidCallback? onMapReady;
  final AssetBundle? assetBundle;
  final PinRepository? pinRepository;
  final ValueChanged<bool>? onDirectionsChanged;
  @override
  State<OdysseyMapScreen> createState() => _OdysseyMapScreenState();
}

class _OdysseyMapScreenState extends State<OdysseyMapScreen> {
  late final _controller = widget.mapController ?? MapController();
  late final _data = OfflineMapData(
    bundle: widget.assetBundle,
    pinRepository: widget.pinRepository,
  );
  late final _actions = MapPinActions(
    controller: _controller,
    data: _data,
    alive: () => mounted && widget.active,
    onCandidate: (pin) {
      if (mounted) setState(() => _candidate = pin);
    },
    onPicked: (pick) {
      if (mounted) setState(() => _pick = pick);
    },
  );
  MapPin? _candidate;
  MapPick? _pick;
  late final _planner = RoutePlanner(
    () => _data.assets!,
    _controller,
    provider: widget.routingProvider,
  );
  final _drawing = MapDrawingController();
  bool _directionsOpened = false;
  bool _toolsOpen = false;

  /// Whether the actions under the search (Directions, Gallery, Tools)
  /// are showing. Hidden until asked for.
  bool _actionsOpen = false;
  bool _satellite = false;
  void _routingChanged() {
    if (_directionsOpened == _planner.opened) return;
    _directionsOpened = _planner.opened;
    if (_directionsOpened) {
      if (_drawing.drawing) _drawing.toggleDrawing();
      if (_toolsOpen && mounted) setState(() => _toolsOpen = false);
    }
    widget.onDirectionsChanged?.call(_directionsOpened);
  }

  var _center = const LatLng(9, 116.5);
  double _zoom = 4.5;

  @override
  void initState() {
    super.initState();
    _planner.addListener(_routingChanged);
    _data.addListener(_changed);
    if (widget.initialDestination != null) {
      _planner.setEndpoint(false, widget.initialDestination!);
    }
    if (widget.initialOrigin != null) {
      _planner.setEndpoint(true, widget.initialOrigin!);
    }
    if (widget.active) _data.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant OdysseyMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) {
      _data.releaseCaches();
    } else if (!oldWidget.active) {
      _data.source?.resume();
      if (_data.source == null) _data.load();
    }
  }

  @override
  void dispose() {
    _data.removeListener(_changed);
    _data.dispose();
    _planner.removeListener(_routingChanged);
    _planner.dispose();
    _drawing.dispose();
    if (widget.mapController == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.theme ?? Theme.of(context);
    final packaged = _data.assets?.prefix.startsWith('packages/') ?? true;
    return Theme(
      data: base.copyWith(
        textTheme: base.textTheme.apply(
          fontFamilyFallback: offlineFontFamilies(packaged),
        ),
      ),
      child: Builder(builder: _buildMap),
    );
  }

  Widget _buildMap(BuildContext context) {
    if (!widget.active) {
      return ColoredBox(color: Theme.of(context).colorScheme.surface);
    }
    if (_data.source == null) {
      return OfflinePackState(
        loading: _data.loading,
        problem: _data.problem,
        onRetry: _data.load,
      );
    }
    return OfflineMapSurface(
      controller: _controller,
      planner: _planner,
      drawing: _drawing,
      toolsOpen: _toolsOpen,
      satellite: _satellite,
      onSetSatellite: (v) => setState(() => _satellite = v),
      actionsOpen: _actionsOpen,
      onToggleActions: () => setState(() {
        _actionsOpen = !_actionsOpen;
        // Hiding the actions also closes the panel opened from them.
        if (!_actionsOpen) _toolsOpen = false;
      }),
      onSearchActive: widget.onSearchActive,
      onPinHere: widget.onPinHere == null
          ? null
          : (pick) => widget.onPinHere!(pick.point, pick.name),
      onToggleTools: () {
        if (!_toolsOpen) {
          if (_planner.opened) _planner.close();
          if (_drawing.drawing) _drawing.toggleDrawing();
        }
        setState(() => _toolsOpen = !_toolsOpen);
      },
      onToggleDrawing: () {
        if (!_drawing.drawing) {
          if (_planner.opened) _planner.close();
          if (_toolsOpen) setState(() => _toolsOpen = false);
        }
        if (_planner.pickingStart != null) _planner.cancelPick();
        _drawing.toggleDrawing();
      },
      data: _data,
      actions: _actions,
      layers: widget.layers,
      chrome: widget.chrome,
      pick: _pick,
      candidate: _candidate,
      galleryRepository: widget.galleryRepository,
      controlsTop: widget.controlsTop,
      attributionBottom: widget.attributionBottom,
      options: MapOptions(
        initialCenter: _center,
        initialZoom: _zoom,
        minZoom: 3,
        maxZoom: 16,
        cameraConstraint: const SeaCameraConstraint(),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: () {
          widget.onMapReady?.call();
          if (widget.initialDestination != null &&
              widget.initialOrigin != null) {
            _planner.calculate();
          }
        },
        onMapEvent: (event) {
          if (event is MapEventNonRotatedSizeChange) {
            final camera = _controller.camera;
            _controller.move(camera.center, camera.zoom);
          }
        },
        onPositionChanged: (camera, _) {
          _center = camera.center;
          _zoom = camera.zoom;
        },
        onTap: (_, point) {
          final hostTap = widget.onTap;
          if (hostTap != null) {
            if (odysseySeaBounds.contains(point)) hostTap(point);
            return;
          }
          if (_drawing.consumeTap(point)) return;
          if (_planner.consumeTap(point)) return;
          FocusScope.of(context).unfocus();
          // A tap first closes what's open: a picked place, the actions.
          if (_pick != null || _candidate != null || _actionsOpen) {
            setState(() {
              _pick = null;
              _candidate = null;
              _actionsOpen = false;
              _toolsOpen = false;
            });
            return;
          }
          if (_planner.opened) return;
          if (odysseySeaBounds.contains(point)) widget.onEmptyTap?.call(point);
        },
      ),
    );
  }
}
