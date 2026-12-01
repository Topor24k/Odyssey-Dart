import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../gallery/gallery_photo.dart';
import '../gallery/map_gallery_page.dart';
import '../layers/hybrid_basemap.dart';
import '../layers/planned_route_layer.dart';
import '../models/map_pin.dart';
import '../services/journey_trail.dart';
import '../services/map_drawing.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';
import '../services/social_map_state.dart';
import 'journey_controls.dart';
import 'map_controls.dart';
import 'map_drawing_layer.dart';
import 'map_pin_actions.dart';
import 'map_pin_layer.dart';
import 'map_tools_sheet.dart';
import 'offline_feedback.dart';
import 'offline_search.dart';
import 'route_overlays.dart';
export 'offline_pack_state.dart';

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
        title: const Text('Map Info & Attribution'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              source.error ??
                  (source.loading
                      ? 'Opening local pack…'
                      : 'Local pack · 11 Southeast Asian countries ready offline'),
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
    final cs = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final media = MediaQuery.sizeOf(context);
    final panelTop = controlsTop + 114;
    final maxToolsHeight =
        (media.height - panelTop - attributionBottom - 56).clamp(140.0, 420.0);

    return ListenableBuilder(
      listenable: Listenable.merge([
        planner,
        drawing,
        data.source!,
        SocialMapState.shared,
      ]),
      builder: (context, _) {
        final social = SocialMapState.shared;
        final surfaceBg = isLight
            ? Colors.white.withValues(alpha: 0.96)
            : cs.surface.withValues(alpha: 0.96);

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
                JourneyTrailLayer(journey: JourneyTrailController.shared),
                MapPinLayer(
                  pins: data.pins,
                  candidate: candidate,
                  onTap: (pin) =>
                      actions.edit(context, pin.point, existing: pin),
                ),
              ],
            ),
            // Quiet frosted secondary action pills (only active tool turns lime)
            Positioned(
              top: controlsTop + 60,
              left: 16,
              right: 76,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _QuietActionPill(
                      icon: Icons.directions,
                      label: 'Directions',
                      active: planner.opened,
                      onTap: planner.opened ? planner.close : planner.open,
                    ),
                    const SizedBox(width: 8),
                    _QuietActionPill(
                      icon: Icons.photo_library_outlined,
                      label: 'Map Gallery',
                      active: false,
                      onTap: () => _openGallery(context),
                    ),
                    const SizedBox(width: 8),
                    _QuietActionPill(
                      icon: toolsOpen ? Icons.close : Icons.widgets_outlined,
                      label: 'Map Tools',
                      active: toolsOpen,
                      onTap: onToggleTools,
                    ),
                    const SizedBox(width: 8),
                    JourneyControls(journey: JourneyTrailController.shared),
                  ],
                ),
              ),
            ),
            // Unified frosted search pill with inline Filter & Saved Pins
            Positioned(
              top: controlsTop,
              left: 16,
              right: 80,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 520,
                  child: OfflineSearch(
                    key: ObjectKey(data.places),
                    index: data.places!,
                    pinCount: data.pins.length,
                    onSelected: (place) => actions.selectPlace(context, place),
                    onSavedPins: () => actions.saved(context),
                  ),
                ),
              ),
            ),
            ...routeOverlays(context, planner, data, controlsTop),
            if (toolsOpen && !planner.opened && !drawing.drawing)
              Positioned(
                top: panelTop,
                left: 16,
                right: 80,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 332,
                      maxHeight: maxToolsHeight,
                    ),
                    child: MapToolsPanel(
                      controller: controller,
                      planner: planner,
                      data: data,
                      journey: JourneyTrailController.shared,
                      onOpenGallery: () => _openGallery(context),
                      onClose: onToggleTools,
                    ),
                  ),
                ),
              ),
            if (drawing.drawing)
              Positioned(
                top: panelTop,
                left: 16,
                right: 80,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: MapDrawingToolbar(drawing: drawing),
                ),
              ),
            if (showZoomControls)
              Positioned(
                top: controlsTop + 64,
                right: 16,
                child: MapZoomButtons(controller: controller),
              ),
            // Joined vertical frosted capsule below "Show everything":
            // Pan + Draw + Layers popover (Editorial / Satellite / Friends / Privacy)
            Positioned(
              top: showZoomControls ? controlsTop + 168 : controlsTop + 172,
              right: showZoomControls ? 16 : 20,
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
                      _CapsuleIconButton(
                        tooltip: drawing.panMode
                            ? 'Pan mode active (tap to exit)'
                            : 'Pan map without dropping pins',
                        icon: Icons.pan_tool_outlined,
                        active: drawing.panMode,
                        onTap: () {
                          if (planner.pickingStart != null) planner.cancelPick();
                          drawing.togglePan();
                        },
                      ),
                      Divider(height: 1, color: cs.outlineVariant),
                      _CapsuleIconButton(
                        tooltip: drawing.drawing
                            ? 'Stop drawing geometry'
                            : 'Draw line or polygon geometry',
                        icon: Icons.draw_outlined,
                        active: drawing.drawing,
                        onTap: onToggleDrawing,
                      ),
                      Divider(height: 1, color: cs.outlineVariant),
                      PopupMenuButton<String>(
                        tooltip: 'Map layers & style',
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
                            child: const Text('Editorial map'),
                          ),
                          CheckedPopupMenuItem(
                            value: 'satellite',
                            checked: satellite,
                            child: const Text('Satellite (Hybrid)'),
                          ),
                          const PopupMenuDivider(),
                          CheckedPopupMenuItem(
                            value: 'friends',
                            checked: social.friendsOnly,
                            child: const Text("Friends' pins only"),
                          ),
                          CheckedPopupMenuItem(
                            value: 'privacy',
                            checked: social.privacyBlurEnabled,
                            child: const Text('Privacy blur (~1 km)'),
                          ),
                        ],
                        child: Container(
                          width: 48,
                          height: 46,
                          color: satellite ? cs.primary : Colors.transparent,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.layers_outlined,
                            size: 21,
                            color: satellite ? cs.onPrimary : cs.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Show inline error banner only if the local pack fails to load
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
            // Quiet bottom-left (i) info & attribution pill
            Positioned(
              left: 16,
              bottom: planner.opened ? 90 : attributionBottom,
              child: Tooltip(
                message: 'Map info & attribution',
                child: Material(
                  color: surfaceBg,
                  elevation: 1,
                  shape: CircleBorder(
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _showMapInfo(context),
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        Icons.info_outline,
                        size: 19,
                        color: cs.onSurface,
                      ),
                    ),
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

class _QuietActionPill extends StatelessWidget {
  const _QuietActionPill({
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
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Material(
      color: active
          ? cs.primary
          : (isLight
                ? Colors.white.withValues(alpha: 0.96)
                : cs.surface.withValues(alpha: 0.96)),
      elevation: 1,
      shape: StadiumBorder(
        side: BorderSide(color: active ? cs.primary : cs.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: active ? cs.onPrimary : cs.onSurface,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: active ? cs.onPrimary : cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapsuleIconButton extends StatelessWidget {
  const _CapsuleIconButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
  });
  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 46,
          color: active ? cs.primary : Colors.transparent,
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 21,
            color: active ? cs.onPrimary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}
