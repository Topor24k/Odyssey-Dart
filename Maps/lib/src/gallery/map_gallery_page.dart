import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../config/map_config.dart';
import '../layers/editorial_map_theme.dart';
import '../layers/local_map_tiles.dart';
import '../models/offline_place.dart';
import '../models/sea_region.dart';
import '../services/journey_trail.dart';
import '../services/map_location.dart';
import '../services/sea_camera_constraint.dart';
import '../services/social_map_state.dart';
import 'camera_capture.dart';
import 'gallery_filters.dart';
import 'gallery_image.dart';
import 'gallery_photo.dart';
import 'photo_markers.dart';
import 'photo_viewer.dart';

class MapGalleryPage extends StatefulWidget {
  const MapGalleryPage({
    super.key,
    this.repository = const MockGalleryPhotoRepository(),
    this.privacy,
    this.journey,
    this.social,
    this.capturePhoto,
    this.location,
    this.initialCenter,
    this.initialZoom,
  });
  final GalleryPhotoRepository repository;
  final LocationPrivacy? privacy;
  final JourneyTrailController? journey;
  final SocialMapState? social;
  final Future<String?> Function()? capturePhoto;
  final MapLocation? location;
  final LatLng? initialCenter;
  final double? initialZoom;
  @override
  State<MapGalleryPage> createState() => _MapGalleryPageState();
}

class _MapGalleryPageState extends State<MapGalleryPage> {
  final _map = MapController();
  late final SocialMapState _social = widget.social ?? SocialMapState.shared;
  late final MapOptions _mapOptions = MapOptions(
    initialCenter:
        widget.initialCenter != null &&
            odysseySeaBounds.contains(widget.initialCenter!)
        ? widget.initialCenter!
        : const LatLng(9, 116.5),
    initialZoom: (widget.initialZoom ?? 4.5).clamp(3.0, 16.0),
    minZoom: 3,
    maxZoom: 16,
    cameraConstraint: const SeaCameraConstraint(),
    interactionOptions: const InteractionOptions(
      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
    ),
    onTap: (_, point) {
      final pending = _pendingPhotoDataUrl;
      if (pending != null && odysseySeaBounds.contains(point)) {
        _pinPhotoAt(pending, point);
      }
    },
  );
  List<GalleryPhoto> _repoPhotos = [];
  String? _country, _user, _error;
  String? _pendingPhotoDataUrl;
  DateTimeRange? _dates;
  bool _loading = true, _capturing = false, _tileFailed = false;
  bool _satellite = false, _gridMode = false;
  int _ticket = 0;

  LocationPrivacy get _activePrivacy => widget.privacy ?? _social.privacy;

  @override
  void initState() {
    super.initState();
    _social.addListener(_onSocialChanged);
    _load();
  }

  void _onSocialChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final photos = await widget.repository.load();
      if (!mounted || ticket != _ticket) return;
      setState(
        () => _repoPhotos = photos
            .where(
              (p) =>
                  countryNames.containsKey(p.country) &&
                  p.lat.isFinite &&
                  p.lng.isFinite &&
                  p.lat >= -11 &&
                  p.lat <= 29 &&
                  p.lng >= 92 &&
                  p.lng <= 141,
            )
            .toList(),
      );
    } on Object {
      if (mounted && ticket == _ticket) {
        setState(() => _error = 'Photos could not be loaded.');
      }
    } finally {
      if (mounted && ticket == _ticket) setState(() => _loading = false);
    }
  }

  Future<void> _centerOnMyLocation() async {
    final loc = widget.location ?? DeviceMapLocation.shared;
    LatLng? point;
    try {
      point = await loc.current(requestPermission: true);
    } on Object {
      point = null;
    }
    if (!mounted) return;
    if (point != null && odysseySeaBounds.contains(point)) {
      _map.move(point, 13);
    } else {
      final reason = loc is DeviceMapLocation && loc.lastError != null
          ? loc.lastError!
          : 'Location unavailable inside Southeast Asia.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(reason)));
    }
  }

  Future<void> _pinPhotoAt(String dataUrl, LatLng point) async {
    final country = detectSeaCountry(point);
    final photo = GalleryPhoto(
      id: 'cam:${DateTime.now().microsecondsSinceEpoch}',
      userId: 'me',
      thumbUrl: dataUrl,
      fullUrl: dataUrl,
      lat: point.latitude,
      lng: point.longitude,
      takenAt: DateTime.now(),
      country: country,
    );
    await _social.addLocalPhoto(photo);
    if (!mounted) return;
    setState(() {
      _pendingPhotoDataUrl = null;
      _gridMode = false;
    });
    final display = photo.displayPoint(_activePrivacy);
    _map.move(display, _map.camera.zoom < 12 ? 13 : _map.camera.zoom);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Photo pinned in ${countryNames[country] ?? country}'
          '${_activePrivacy == LocationPrivacy.approx1km ? ' (~1 km privacy blur)' : ' (exact)'}',
        ),
      ),
    );
  }

  Future<void> _captureFromCamera() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    try {
      final dataUrl =
          await (widget.capturePhoto ?? captureCameraPhotoDataUrl)();
      if (!mounted) return;
      if (dataUrl == null || dataUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No photo captured. Allow camera permission in Chrome or pick an image file.',
            ),
          ),
        );
        return;
      }
      final choice = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pin photo location',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose whether to pin this photo using your current GPS location or tap a spot on the map.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  icon: const Icon(Icons.my_location_rounded),
                  label: const Text('Use my current GPS location'),
                  onPressed: () => Navigator.pop(ctx, 'gps'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.touch_app_outlined),
                  label: const Text('Pick location on map'),
                  onPressed: () => Navigator.pop(ctx, 'map'),
                ),
              ],
            ),
          ),
        ),
      );
      if (!mounted || choice == null) return;
      if (choice == 'gps') {
        LatLng? point;
        final loc = widget.location ?? DeviceMapLocation.shared;
        try {
          point = await loc.current(requestPermission: true);
        } on Object {
          point = null;
        }
        if (!mounted) return;
        if (point != null && odysseySeaBounds.contains(point)) {
          await _pinPhotoAt(dataUrl, point);
          return;
        }
        final reason = point != null
            ? 'Detected location is outside Southeast Asia.'
            : (loc is DeviceMapLocation && loc.lastError != null
                  ? loc.lastError!
                  : 'Current GPS location unavailable.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$reason Tap the map to place your photo.')),
        );
      }
      setState(() {
        _gridMode = false;
        _pendingPhotoDataUrl = dataUrl;
      });
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  void _showAttribution() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Map Gallery Info'),
        content: const Text(
          'Geotagged Southeast Asia photo gallery with optional ~1 km privacy blur.\n\n'
          '© MapTiler © OpenStreetMap contributors · Protomaps · GeoNames',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(covariant MapGalleryPage old) {
    super.didUpdateWidget(old);
    if (old.repository != widget.repository) _load();
  }

  @override
  void dispose() {
    _ticket++;
    _social.removeListener(_onSocialChanged);
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Yours, friends' shared through your account, then any the host adds.
    final allPhotos = [
      ..._social.localPhotos,
      ..._social.friendPhotos,
      ..._repoPhotos,
    ];
    final friendFiltered = _social.friendsOnly
        ? allPhotos
              .where(
                (p) => p.userId == 'me' || _social.friendIds.contains(p.userId),
              )
              .toList()
        : allPhotos;
    final photos = filterPhotos(
      friendFiltered,
      country: _country,
      user: _user,
      dates: _dates,
    );
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pad = MediaQuery.paddingOf(context);
    final surfaceBg = dark
        ? cs.surface.withValues(alpha: 0.96)
        : Colors.white.withValues(alpha: 0.96);

    return Scaffold(
      body: Stack(
        children: [
          // 1. Full-bleed Map OR Photo Grid
          if (!_gridMode)
            FlutterMap(
              mapController: _map,
              options: _mapOptions,
              children: [
                if (MapConfig.networkEnabled &&
                    MapConfig.maptilerKey.isNotEmpty &&
                    !_tileFailed)
                  TileLayer(
                    key: ValueKey((_satellite, dark)),
                    urlTemplate: MapConfig.tiles(_satellite, dark: dark),
                    userAgentPackageName: 'odyssey_map',
                    maxNativeZoom: _satellite ? 20 : 19,
                    tileBuilder: _satellite
                        ? null
                        : EditorialMapTheme.tileBuilder(dark: dark),
                    errorTileCallback: (_, _, _) {
                      if (!_tileFailed && mounted) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && !_tileFailed) {
                            setState(() => _tileFailed = true);
                          }
                        });
                      }
                    },
                  )
                else
                  odysseyLocalTiles(),
                PhotoMarkers(
                  photos: photos,
                  privacy: _activePrivacy,
                  controller: _map,
                  journey: widget.journey,
                  onDeletePhoto: (p) => _social.deleteLocalPhoto(p.id),
                ),
              ],
            )
          else
            ColoredBox(
              color: cs.surface,
              child: photos.isEmpty
                  ? const Center(
                      child: Text(
                        'No photos yet — tap "Take photo" to capture with your camera.',
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        pad.top + 76,
                        16,
                        pad.bottom + 92,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                          ),
                      itemCount: photos.length,
                      itemBuilder: (context, i) {
                        final photo = photos[i];
                        return GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PhotoViewer(
                                photos: [photo],
                                journey: widget.journey,
                                onDeletePhoto: (p) =>
                                    _social.deleteLocalPhoto(p.id),
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                GalleryImage(photo.thumbUrl, fit: BoxFit.cover),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Color(0xB3000000),
                                        ],
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            countryNames[photo.country] ??
                                                photo.country,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          tooltip: 'Show on map',
                                          icon: const Icon(
                                            Icons.place_outlined,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            setState(() => _gridMode = false);
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                                  if (mounted) {
                                                    _map.move(
                                                      photo.displayPoint(
                                                        _activePrivacy,
                                                      ),
                                                      13,
                                                    );
                                                  }
                                                });
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

          // 2. Floating Top Strip (Back circle + Filter pill + ~1 km blur pill)
          Positioned(
            top: pad.top + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                if (Navigator.of(context).canPop()) ...[
                  Tooltip(
                    message: 'Back',
                    child: Material(
                      color: surfaceBg,
                      elevation: 2,
                      shape: CircleBorder(
                        side: BorderSide(color: cs.outlineVariant),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).maybePop(),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: GalleryFilters(
                    photos: allPhotos,
                    country: _country,
                    user: _user,
                    dates: _dates,
                    onCountry: (s) => setState(() => _country = s),
                    onUser: (s) => setState(() => _user = s),
                    onDates: (s) => setState(() => _dates = s),
                    userLabel: _social.nameOf,
                  ),
                ),
                if (widget.privacy == null) ...[
                  const SizedBox(width: 10),
                  Material(
                    color: _social.privacyBlurEnabled ? cs.primary : surfaceBg,
                    elevation: 2,
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: _social.privacyBlurEnabled
                            ? cs.primary
                            : cs.outlineVariant,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () =>
                          _social.setPrivacyBlur(!_social.privacyBlurEnabled),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _social.privacyBlurEnabled
                                  ? Icons.verified_user_outlined
                                  : Icons.location_on_outlined,
                              size: 16,
                              color: _social.privacyBlurEnabled
                                  ? cs.onPrimary
                                  : cs.onSurface,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '~1 km blur',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _social.privacyBlurEnabled
                                    ? cs.onPrimary
                                    : cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // 3. Joined Right-Edge Vertical Capsule (+ / − / My Location / Layers)
          if (!_gridMode)
            Positioned(
              right: 16,
              top: pad.top + 88,
              child: Material(
                color: surfaceBg,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  width: 48,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _GalleryRailButton(
                        tooltip: 'Zoom in',
                        icon: Icons.add,
                        onTap: () {
                          final c = _map.camera;
                          _map.move(c.center, (c.zoom + 1).clamp(3, 16));
                        },
                      ),
                      Divider(height: 1, color: cs.outlineVariant),
                      _GalleryRailButton(
                        tooltip: 'Zoom out',
                        icon: Icons.remove,
                        onTap: () {
                          final c = _map.camera;
                          _map.move(c.center, (c.zoom - 1).clamp(3, 16));
                        },
                      ),
                      Divider(height: 1, color: cs.outlineVariant),
                      _GalleryRailButton(
                        tooltip: 'Center on my location',
                        icon: Icons.my_location_rounded,
                        onTap: _centerOnMyLocation,
                      ),
                      Divider(height: 1, color: cs.outlineVariant),
                      PopupMenuButton<String>(
                        tooltip: 'Map layers',
                        onSelected: (v) => setState(() {
                          _satellite = v == 'satellite';
                          _tileFailed = false;
                        }),
                        itemBuilder: (_) => [
                          CheckedPopupMenuItem(
                            value: 'editorial',
                            checked: !_satellite,
                            child: const Text('Editorial map'),
                          ),
                          CheckedPopupMenuItem(
                            value: 'satellite',
                            checked: _satellite,
                            child: const Text('Satellite (Hybrid)'),
                          ),
                        ],
                        child: Container(
                          width: 48,
                          height: 46,
                          color: _satellite ? cs.primary : Colors.transparent,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.layers_outlined,
                            size: 21,
                            color: _satellite ? cs.onPrimary : cs.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 4. Tap-to-place banner when placing a captured photo manually
          if (_pendingPhotoDataUrl != null)
            Positioned(
              top: pad.top + 68,
              left: 16,
              right: 76,
              child: Center(
                child: Material(
                  color: cs.secondary,
                  elevation: 4,
                  shape: const StadiumBorder(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_location_alt_outlined,
                          color: cs.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Tap the map where you took this photo',
                            style: TextStyle(
                              color: cs.onSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Cancel placement',
                          icon: Icon(
                            Icons.close,
                            color: cs.onSecondary,
                            size: 18,
                          ),
                          onPressed: () =>
                              setState(() => _pendingPhotoDataUrl = null),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          if (_loading) const Center(child: CircularProgressIndicator()),
          if (!_loading &&
              !_gridMode &&
              _error == null &&
              photos.isEmpty &&
              _pendingPhotoDataUrl == null)
            Center(
              child: Material(
                color: surfaceBg,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  child: Text(
                    'No photos yet — tap "Take photo" to capture with your camera.',
                  ),
                ),
              ),
            ),
          if (_error != null)
            Center(
              child: Card(
                child: TextButton(
                  onPressed: _load,
                  child: Text('$_error Retry'),
                ),
              ),
            ),
          // Photos waiting to upload, or a delete that didn't go through.
          if (_social.syncProblem != null && _error == null)
            Positioned(
              left: 16,
              right: 16,
              bottom: pad.bottom + 84,
              child: Material(
                color: surfaceBg,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cloud_off_outlined,
                        size: 18,
                        color: cs.onSurface,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_social.syncProblem!)),
                      TextButton(
                        onPressed: _social.load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 5. Bottom Floating Bar: (i) info pill | Map/Grid switcher | Take photo CTA
          Positioned(
            left: 16,
            right: 16,
            bottom: pad.bottom + 16,
            child: Row(
              children: [
                Tooltip(
                  message: 'Map Gallery info & attribution',
                  child: Material(
                    color: surfaceBg,
                    elevation: 2,
                    shape: CircleBorder(
                      side: BorderSide(color: cs.outlineVariant),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _showAttribution,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.info_outline,
                          size: 19,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Material(
                  color: surfaceBg,
                  elevation: 2,
                  shape: StadiumBorder(
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ModeSegment(
                          icon: Icons.map_outlined,
                          label: 'Map',
                          selected: !_gridMode,
                          onTap: () => setState(() => _gridMode = false),
                        ),
                        _ModeSegment(
                          icon: Icons.grid_view_rounded,
                          label: 'Grid',
                          selected: _gridMode,
                          onTap: () => setState(() => _gridMode = true),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Material(
                  color: cs.primary,
                  elevation: 3,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _capturing ? null : _captureFromCamera,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.camera_alt_outlined,
                            size: 18,
                            color: cs.onPrimary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _capturing ? 'Opening…' : 'Take photo',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: cs.onPrimary,
                            ),
                          ),
                        ],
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
  }
}

class _GalleryRailButton extends StatelessWidget {
  const _GalleryRailButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 46,
        child: Icon(
          icon,
          size: 21,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.secondary : Colors.transparent,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? cs.onSecondary : cs.onSurface,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? cs.onSecondary : cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
