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

/// Motion shared with the host app: quick, and easing out softly.
const _enter = Duration(milliseconds: 260);
const _ease = Cubic(0.16, 1, 0.3, 1);

/// The map and what floats on it. The map comes first: at rest only the
/// search shows. Its one button reveals the actions (Directions, Gallery,
/// Tools), and panels open only when one is chosen.
class OfflineMapSurface extends StatelessWidget {
  const OfflineMapSurface({
    super.key,
    required this.controller,
    required this.planner,
    required this.drawing,
    required this.toolsOpen,
    required this.actionsOpen,
    required this.satellite,
    required this.onSetSatellite,
    required this.onToggleTools,
    required this.onToggleActions,
    required this.onToggleDrawing,
    required this.options,
    required this.data,
    required this.actions,
    required this.layers,
    required this.controlsTop,
    required this.attributionBottom,
    this.chrome = true,
    this.pick,
    this.candidate,
    this.galleryRepository,
    this.onSearchActive,
    this.onPinHere,
  });
  final MapController controller;
  final RoutePlanner planner;
  final MapDrawingController drawing;
  final bool toolsOpen;
  final bool actionsOpen;
  final bool satellite;
  final ValueChanged<bool> onSetSatellite;
  final VoidCallback onToggleTools;
  final VoidCallback onToggleActions;
  final VoidCallback onToggleDrawing;
  final MapOptions options;
  final OfflineMapData data;
  final MapPinActions actions;
  final List<Widget> layers;
  final double controlsTop;
  final double attributionBottom;

  /// Whether search and actions show. The host hides them while it uses
  /// the map for something else, like placing a story's pin.
  final bool chrome;

  /// The place picked in search or saved places, shown in a card.
  final MapPick? pick;
  final MapPin? candidate;
  final GalleryPhotoRepository? galleryRepository;

  /// Told when search results start or stop showing.
  final ValueChanged<bool>? onSearchActive;

  /// When set, the place card offers to pin a story there.
  final ValueChanged<MapPick>? onPinHere;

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
    final offline = HybridBasemap.showingOffline.value;
    Widget row(String who, String what) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$who  ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: what),
          ],
        ),
      ),
    );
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
                  (offline
                      ? 'Showing the offline map: no connection to the online '
                            'map right now.'
                      : 'Showing the online map. If you lose signal, the '
                            'offline map takes over.'),
            ),
            row('MapTiler', 'the online map and satellite, and search.'),
            row(
              'Protomaps',
              'the offline map of 11 Southeast Asian countries, kept on '
                  'this phone.',
            ),
            row('GeoNames', 'the offline list of place names for search.'),
            row(
              'OpenStreetMap',
              'the map data under all of them, and search through Photon.',
            ),
            const SizedBox(height: 12),
            Text(
              '© MapTiler © OpenStreetMap contributors · Protomaps · '
              'GeoNames (CC BY 4.0)',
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
    final maxToolsHeight =
        (media.height - panelTop - attributionBottom - 56).clamp(140.0, 460.0);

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
        // A trail being recorded always shows its stop, even at rest.
        final showActions = actionsOpen || journey.recording;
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
              // The actions, revealed from under the search.
              Positioned(
                top: actionsTop,
                left: 16,
                right: 16,
                child: AnimatedSwitcher(
                  duration: _enter,
                  switchInCurve: _ease,
                  switchOutCurve: Curves.easeIn,
                  // Lined up with the search's left edge, like the panels.
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, -0.35),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: !showActions
                      ? const SizedBox.shrink()
                      : SingleChildScrollView(
                          key: const ValueKey('actions'),
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              if (actionsOpen) ...[
                                _ActionChip(
                                  icon: Icons.directions_rounded,
                                  label: 'Directions',
                                  active: planner.opened,
                                  onTap: planner.opened
                                      ? planner.close
                                      : planner.open,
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
                                  icon: Icons.tune_rounded,
                                  label: 'Tools',
                                  active: toolsOpen,
                                  onTap: onToggleTools,
                                ),
                              ],
                              if (journey.recording) ...[
                                if (actionsOpen) const SizedBox(width: 8),
                                JourneyControls(journey: journey),
                              ],
                            ],
                          ),
                        ),
                ),
              ),
              ...routeOverlays(context, planner, data, controlsTop),
              if (toolsOpen && !planner.opened && !drawing.drawing)
                Positioned(
                  top: panelTop,
                  left: 16,
                  right: 16,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 360,
                        maxHeight: maxToolsHeight,
                      ),
                      child: MapToolsPanel(
                        controller: controller,
                        planner: planner,
                        data: data,
                        journey: journey,
                        satellite: satellite,
                        onSetSatellite: onSetSatellite,
                        onSavedPlaces: () {
                          onToggleTools();
                          actions.saved(context);
                        },
                        onAbout: () => _showMapInfo(context),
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
                  right: 16,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: MapDrawingToolbar(drawing: drawing),
                  ),
                ),
              if (showPick)
                Positioned(
                  top: actionsOpen ? panelTop : actionsTop,
                  left: 16,
                  right: 16,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: _PlaceCard(
                        key: ValueKey(pick),
                        pick: pick!,
                        onPinHere: onPinHere == null
                            ? null
                            : () {
                                final here = pick!;
                                actions.onPicked(null);
                                actions.onCandidate(null);
                                onPinHere!(here);
                              },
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
                  left: 16,
                  right: 16,
                  bottom: attributionBottom + 28,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OfflineFeedback(
                      source: data.source!,
                      onRetry: data.load,
                    ),
                  ),
                ),
              // The map's credit, as its data's licences ask: small, quiet.
              if (!planner.opened)
                Positioned(
                  left: 12,
                  bottom: attributionBottom,
                  child: _Credit(onTap: () => _showMapInfo(context)),
                ),
              // Search across the top: drawn last, so its results cover the
              // rest.
              Positioned(
                top: controlsTop,
                left: 16,
                right: 16,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: OfflineSearch(
                      key: ObjectKey(data.places),
                      index: data.places!,
                      actionsOpen: actionsOpen,
                      onToggleActions: onToggleActions,
                      onActiveChanged: onSearchActive,
                      near: () => controller.camera.center,
                      onSelected: (place) =>
                          actions.selectPlace(context, place),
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
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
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

/// The map's data credit. Tap for more about the map.
class _Credit extends StatelessWidget {
  const _Credit({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'About this map',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mapSurfaceColor(context).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            // Names the map that's drawing right now.
            child: ValueListenableBuilder<bool>(
              valueListenable: HybridBasemap.showingOffline,
              builder: (context, offline, _) => Text(
                offline
                    ? '© Protomaps © OpenStreetMap'
                    : '© MapTiler © OpenStreetMap',
                style: TextStyle(
                  fontSize: 10,
                  color: cs.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A searched or saved place: where it is, and what you can do there.
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    super.key,
    required this.pick,
    required this.onDirections,
    required this.onSave,
    required this.onClose,
    this.onPinHere,
  });
  final MapPick pick;
  final VoidCallback? onPinHere;
  final VoidCallback onDirections;
  final VoidCallback onSave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final saved = pick.pin != null;
    final stadium = const StadiumBorder();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _enter,
      curve: _ease,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * -12),
          child: child,
        ),
      ),
      child: MapSurface(
        radius: 24,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                        const SizedBox(height: 2),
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
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (onPinHere != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: stadium,
                    ),
                    onPressed: onPinHere,
                    icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                    label: const Text('Pin a story here'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(42),
                        shape: stadium,
                      ),
                      onPressed: onDirections,
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: const Text('Directions'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(42),
                        shape: stadium,
                      ),
                      onPressed: onSave,
                      icon: Icon(
                        saved
                            ? Icons.edit_outlined
                            : Icons.bookmark_add_outlined,
                        size: 18,
                      ),
                      label: Text(saved ? 'Rename' : 'Save'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
