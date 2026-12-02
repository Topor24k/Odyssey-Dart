import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../gallery/gallery_photo.dart';
import '../gallery/map_gallery_page.dart';
import '../layers/hybrid_basemap.dart';
import '../layers/planned_route_layer.dart';
import '../models/map_pin.dart';
import '../models/walking_route.dart';
import '../services/journey_trail.dart';
import '../services/map_drawing.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';
import '../services/social_map_state.dart';
import 'journey_controls.dart';
import 'map_drawing_layer.dart';
import 'map_pin_actions.dart';
import 'map_pin_layer.dart';
import 'map_style.dart';
import 'map_tools_sheet.dart';
import 'offline_feedback.dart';
import 'offline_search.dart';
import 'route_overlays.dart';
export 'offline_pack_state.dart';

/// The map and what floats on it. The map comes first: search across the
/// top, one row of actions under it, one small control capsule on the
/// right, and panels that open only when asked for.
class OfflineMapSurface extends StatelessWidget {
  const OfflineMapSurface({
    super.key,
    required this.controller,
    required this.planner,
    required this.drawing,
    required this.toolsOpen,
    required this.satellite,
    required this.onSetSatellite,
    required this.onToggleTools,
    required this.onToggleDrawing,
    required this.options,
    required this.data,
    required this.actions,
    required this.layers,
    required this.showZoomControls,
    required this.controlsTop,
    required this.attributionBottom,
    this.chrome = true,
    this.pick,
    this.candidate,
    this.galleryRepository,
  });
  final MapController controller;
  final RoutePlanner planner;
  final MapDrawingController drawing;
  final bool toolsOpen;
  final bool satellite;
  final ValueChanged<bool> onSetSatellite;
  final VoidCallback onToggleTools;
  final VoidCallback onToggleDrawing;
  final MapOptions options;
  final OfflineMapData data;
  final MapPinActions actions;
  final List<Widget> layers;
  final bool showZoomControls;
  final double controlsTop;
  final double attributionBottom;

  /// Whether search, actions and controls show. The host hides them while
  /// it uses the map for something else, like placing a story's pin.
  final bool chrome;

  /// The place picked in search or saved places, shown in a card.
  final MapPick? pick;
  final MapPin? candidate;
  final GalleryPhotoRepository? galleryRepository;

  void _openGallery(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapGalleryPage(
          repository: galleryRepository ?? const MockGalleryPhotoRepository(),
          journey: JourneyTrailController.shared,
          initialCenter: controller.camera.center,
          initialZoom: controller.camera.zoom,
        ),
      ),
    );
  }

  void _showMapInfo(BuildContext context) {
    final source = data.source!;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('About this map'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              source.error ??
                  (source.loading
                      ? 'Opening the offline map…'
                      : 'Online map, with an offline copy of 11 Southeast '
                            'Asian countries for when you lose signal.'),
            ),
            const SizedBox(height: 12),
            Text(
              '© MapTiler © OpenStreetMap contributors · Protomaps · GeoNames',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          if (source.error != null)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                data.load();
              },
              child: const Text('Retry'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final actionsTop = controlsTop + 60;
    final panelTop = controlsTop + 114;
    final maxToolsHeight = (media.height - panelTop - attributionBottom - 56)
        .clamp(140.0, 420.0);

    return ListenableBuilder(
      listenable: Listenable.merge([
        planner,
        drawing,
        data.source!,
        SocialMapState.shared,
        JourneyTrailController.shared,
      ]),
      builder: (context, _) {
        final journey = JourneyTrailController.shared;
        final showPick =
            pick != null && !planner.opened && !toolsOpen && !drawing.drawing;
        return Stack(
          children: [
            FlutterMap(
              mapController: controller,
              options: options,
              children: [
                HybridBasemap(
                  key: ObjectKey(data.source),
                  source: data.source!,
                  controls: false,
                  satellite: satellite,
                ),
                ...layers,
                MapDrawingLayer(drawing: drawing),
                PlannedRouteLayer(planner: planner),
                JourneyTrailLayer(journey: journey),
                MapPinLayer(
                  pins: data.pins,
                  candidate: candidate,
                  onTap: (pin) =>
                      actions.edit(context, pin.point, existing: pin),
                ),
              ],
            ),
            if (chrome) ...[
              // One row of actions; a trail being recorded shows its stop.
              Positioned(
                top: actionsTop,
                left: 16,
                right: 70,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _ActionChip(
                        icon: Icons.directions_rounded,
                        label: 'Directions',
                        active: planner.opened,
                        onTap: planner.opened ? planner.close : planner.open,
                      ),
                      const SizedBox(width: 8),
                      _ActionChip(
                        icon: Icons.photo_library_outlined,
                        label: 'Gallery',
                        active: false,
                        onTap: () => _openGallery(context),
                      ),
                      const SizedBox(width: 8),
                      _ActionChip(
                        icon: toolsOpen
                            ? Icons.close_rounded
                            : Icons.tune_rounded,
                        label: 'Tools',
                        active: toolsOpen,
                        onTap: onToggleTools,
                      ),
                      if (journey.recording) ...[
                        const SizedBox(width: 8),
                        JourneyControls(journey: journey),
                      ],
                    ],
                  ),
                ),
              ),
              // One small capsule: layers, then zoom.
              Positioned(
                top: actionsTop,
                right: 16,
                child: _ControlCapsule(
                  controller: controller,
                  satellite: satellite,
                  onSetSatellite: onSetSatellite,
                  showZoom: showZoomControls,
                ),
              ),
              ...routeOverlays(context, planner, data, controlsTop),
              if (toolsOpen && !planner.opened && !drawing.drawing)
                Positioned(
                  top: panelTop,
                  left: 16,
                  right: 76,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 340,
                        maxHeight: maxToolsHeight,
                      ),
                      child: MapToolsPanel(
                        controller: controller,
                        planner: planner,
                        data: data,
                        journey: journey,
                        onOpenGallery: () => _openGallery(context),
                        onMeasure: () {
                          onToggleTools();
                          onToggleDrawing();
                        },
                        onClose: onToggleTools,
                      ),
                    ),
                  ),
                ),
              if (drawing.drawing)
                Positioned(
                  top: panelTop,
                  left: 16,
                  right: 76,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: MapDrawingToolbar(drawing: drawing),
                  ),
                ),
              if (showPick)
                Positioned(
                  top: panelTop,
                  left: 16,
                  right: 76,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: _PlaceCard(
                        pick: pick!,
                        onDirections: () {
                          planner.setEndpoint(
                            false,
                            RouteEndpoint(pick!.name, pick!.point),
                          );
                          actions.onPicked(null);
                          actions.onCandidate(null);
                          planner.open();
                        },
                        onSave: () => actions.edit(
                          context,
                          pick!.point,
                          place: pick!.place,
                          existing: pick!.pin,
                        ),
                        onClose: () {
                          actions.onPicked(null);
                          actions.onCandidate(null);
                        },
                      ),
                    ),
                  ),
                ),
              if (data.source!.error != null && !planner.opened)
                Positioned(
                  left: 64,
                  right: 16,
                  bottom: attributionBottom,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OfflineFeedback(
                      source: data.source!,
                      onRetry: data.load,
                    ),
                  ),
                ),
              // Search across the top: drawn last, so its results cover the rest.
              Positioned(
                top: controlsTop,
                left: 16,
                right: 16,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: OfflineSearch(
                      key: ObjectKey(data.places),
                      index: data.places!,
                      pinCount: data.pins.length,
                      onSelected: (place) =>
                          actions.selectPlace(context, place),
                      onSavedPins: () => actions.saved(context),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                bottom: planner.opened ? 90 : attributionBottom,
                child: Tooltip(
                  message: 'About this map',
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: MapSurface(
                      radius: 20,
                      child: InkWell(
                        onTap: () => _showMapInfo(context),
                        child: const Icon(Icons.info_outline_rounded, size: 19),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A labelled action under the search. Only the active one turns lime.
class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = active ? cs.onPrimary : cs.onSurface;
    return Semantics(
      button: true,
      selected: active,
      child: MapSurface(
        radius: 99,
        selected: active,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 17, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: color,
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
}

/// Layers (map or satellite, friends, privacy), then zoom in and out.
class _ControlCapsule extends StatelessWidget {
  const _ControlCapsule({
    required this.controller,
    required this.satellite,
    required this.onSetSatellite,
    required this.showZoom,
  });
  final MapController controller;
  final bool satellite;
  final ValueChanged<bool> onSetSatellite;
  final bool showZoom;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final social = SocialMapState.shared;
    Widget button(IconData icon, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 21, color: cs.onSurface),
        ),
      ),
    );
    void zoom(double by) {
      final c = controller.camera;
      controller.move(c.center, (c.zoom + by).clamp(3, 16));
    }

    return MapSurface(
      radius: 22,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupMenuButton<String>(
            tooltip: 'Map style and layers',
            onSelected: (value) {
              if (value == 'editorial') onSetSatellite(false);
              if (value == 'satellite') onSetSatellite(true);
              if (value == 'friends') {
                social.setFriendsOnly(!social.friendsOnly);
              }
              if (value == 'privacy') {
                social.setPrivacyBlur(!social.privacyBlurEnabled);
              }
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: 'editorial',
                checked: !satellite,
                child: const Text('Map'),
              ),
              CheckedPopupMenuItem(
                value: 'satellite',
                checked: satellite,
                child: const Text('Satellite'),
              ),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(
                value: 'friends',
                checked: social.friendsOnly,
                child: const Text("Only friends' photos"),
              ),
              CheckedPopupMenuItem(
                value: 'privacy',
                checked: social.privacyBlurEnabled,
                child: const Text('Privacy blur (~1 km)'),
              ),
            ],
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                satellite ? Icons.satellite_alt_rounded : Icons.layers_outlined,
                size: 21,
                color: cs.onSurface,
              ),
            ),
          ),
          if (showZoom) ...[
            Divider(height: 1, color: cs.outlineVariant),
            button(Icons.add_rounded, 'Zoom in', () => zoom(1)),
            Divider(height: 1, color: cs.outlineVariant),
            button(Icons.remove_rounded, 'Zoom out', () => zoom(-1)),
          ],
        ],
      ),
    );
  }
}

/// A searched or saved place: where it is, and what you can do there.
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.pick,
    required this.onDirections,
    required this.onSave,
    required this.onClose,
  });
  final MapPick pick;
  final VoidCallback onDirections;
  final VoidCallback onSave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final saved = pick.pin != null;
    return MapSurface(
      radius: 20,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pick.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        pick.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.65,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: onDirections,
                  icon: const Icon(Icons.directions_rounded, size: 18),
                  label: const Text('Directions'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: onSave,
                  icon: Icon(
                    saved ? Icons.edit_outlined : Icons.bookmark_add_outlined,
                    size: 18,
                  ),
                  label: Text(saved ? 'Rename' : 'Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
