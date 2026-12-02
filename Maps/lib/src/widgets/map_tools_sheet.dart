import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../config/map_config.dart';
import '../models/map_pin.dart';
import '../models/offline_place.dart';
import '../routing/routing_provider.dart';
import '../services/journey_trail.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';
import '../services/social_map_state.dart';
import 'map_style.dart';
import 'share_location_sheet.dart';

/// Compact floating Map Tools card that stays neatly bounded above the bottom
/// map chrome (never hitting the bottom edge of the screen).
class MapToolsPanel extends StatelessWidget {
  const MapToolsPanel({
    super.key,
    required this.controller,
    required this.planner,
    required this.data,
    required this.journey,
    required this.onOpenGallery,
    required this.onClose,
    this.onMeasure,
    this.satellite = false,
    this.onSetSatellite,
    this.onSavedPlaces,
    this.onAbout,
    this.social,
  });

  final MapController controller;
  final RoutePlanner planner;
  final OfflineMapData data;
  final JourneyTrailController journey;
  final VoidCallback onOpenGallery;
  final VoidCallback onClose;

  /// Starts measuring a distance or an area on the map.
  final VoidCallback? onMeasure;

  /// The map's style: the drawn map, or satellite photos.
  final bool satellite;
  final ValueChanged<bool>? onSetSatellite;

  /// Opens your saved places.
  final VoidCallback? onSavedPlaces;

  /// About the map and its data credits.
  final VoidCallback? onAbout;
  final SocialMapState? social;

  @override
  Widget build(BuildContext context) {
    final state = social ?? SocialMapState.shared;
    // Counting visited countries can change state: do it after this frame,
    // never while building.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => state.syncVisitedFromData(state.localPhotos, data.pins),
    );

    return ListenableBuilder(
      listenable: Listenable.merge([state, journey, data]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        final center = controller.camera.center;

        final timelinePoints = <(LatLng, String)>[
          for (var i = 0; i < journey.points.length; i++)
            (journey.points[i], 'Trail stop ${i + 1}'),
          for (final p in state.localPhotos.reversed)
            (
              p.displayPoint(state.privacy),
              'Photo · ${countryNames[p.country] ?? p.country}',
            ),
        ];

        final nearby = <_NearbyItem>[
          for (final pin in data.pins)
            _NearbyItem(
              title: pin.name,
              subtitle: 'Saved pin',
              point: pin.point,
              metres: haversineMetres(center, pin.point),
              saved: true,
            ),
          for (final photo in state.localPhotos)
            if (!state.friendsOnly || state.friendIds.contains(photo.userId))
              _NearbyItem(
                title:
                    'Photo in ${countryNames[photo.country] ?? photo.country}',
                subtitle: photo.userId == 'me' ? 'Your photo' : photo.userId,
                point: photo.displayPoint(state.privacy),
                metres: haversineMetres(
                  center,
                  photo.displayPoint(state.privacy),
                ),
                saved: false,
              ),
        ]..sort((a, b) => a.metres.compareTo(b.metres));

        return MapSurface(
          radius: 22,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tools',
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.photo_library_outlined, size: 16),
                      label: const Text('Gallery'),
                      onPressed: () {
                        onClose();
                        onOpenGallery();
                      },
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Close map tools',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: cs.outlineVariant),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onSetSatellite != null) ...[
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            selectedBackgroundColor: cs.onSurface,
                            selectedForegroundColor: cs.surface,
                          ),
                          segments: const [
                            ButtonSegment(
                              value: false,
                              icon: Icon(Icons.map_outlined, size: 18),
                              label: Text('Map'),
                            ),
                            ButtonSegment(
                              value: true,
                              icon: Icon(Icons.satellite_alt_rounded, size: 18),
                              label: Text('Satellite'),
                            ),
                          ],
                          selected: {satellite},
                          onSelectionChanged: (v) => onSetSatellite!(v.first),
                        ),
                        const SizedBox(height: 10),
                      ],
                      // The two things people come here to start.
                      Row(
                        children: [
                          Expanded(
                            child: _ToolButton(
                              icon: journey.recording
                                  ? Icons.stop_circle_outlined
                                  : Icons.route_rounded,
                              label: journey.recording
                                  ? 'Stop trail'
                                  : 'Start trail',
                              filled: journey.recording,
                              onTap: () async {
                                if (journey.recording) {
                                  await journey.stop();
                                } else {
                                  await journey.start();
                                }
                                if (context.mounted && journey.error != null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(journey.error!)),
                                  );
                                }
                              },
                            ),
                          ),
                          if (onMeasure != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ToolButton(
                                icon: Icons.straighten_rounded,
                                label: 'Measure',
                                onTap: onMeasure!,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (onSavedPlaces != null)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.bookmarks_outlined),
                          title: Text('Saved places · ${data.pins.length}'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: onSavedPlaces,
                        ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Privacy blur (~1 km)'),
                        subtitle: const Text('Protects homes & lodging'),
                        value: state.privacyBlurEnabled,
                        onChanged: state.setPrivacyBlur,
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text("Only friends' photos"),
                        value: state.friendsOnly,
                        onChanged: state.setFriendsOnly,
                      ),
                      Divider(height: 12, color: cs.outlineVariant),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                            label: const Text('Share location / QR'),
                            onPressed: () => showShareLocationSheet(
                              context,
                              point: planner.to?.point ?? center,
                              label: planner.to?.name ?? 'Odyssey Map Spot',
                              social: state,
                            ),
                          ),
                          FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: Icon(
                              state.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 16,
                            ),
                            label: Text(
                              state.playing
                                  ? 'Pause'
                                  : 'Timeline (${timelinePoints.length})',
                            ),
                            onPressed: timelinePoints.isEmpty
                                ? null
                                : () {
                                    if (state.playing) {
                                      state.stopPlayback();
                                    } else {
                                      state.startPlayback(
                                        timelinePoints.length,
                                        (i) => controller.move(
                                          timelinePoints[i].$1,
                                          14,
                                        ),
                                      );
                                    }
                                  },
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.route_outlined, size: 16),
                            label: const Text('Share trail'),
                            onPressed: journey.points.isEmpty
                                ? null
                                : () async {
                                    final text = state.buildTrailShareText(
                                      journey.points,
                                      journey.attachedPhotos.length,
                                    );
                                    await Clipboard.setData(
                                      ClipboardData(text: text),
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Journey trail summary copied',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                          ),
                        ],
                      ),
                      if (timelinePoints.isNotEmpty)
                        Slider(
                          value: state.playbackIndex
                              .clamp(0, timelinePoints.length - 1)
                              .toDouble(),
                          min: 0,
                          max: (timelinePoints.length - 1)
                              .clamp(0, 100000)
                              .toDouble(),
                          divisions: timelinePoints.length > 1
                              ? timelinePoints.length - 1
                              : null,
                          onChanged: timelinePoints.length > 1
                              ? (v) => state.seekPlayback(
                                  v.round(),
                                  (i) =>
                                      controller.move(timelinePoints[i].$1, 14),
                                )
                              : null,
                        ),
                      ExpansionTile(
                        dense: true,
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          'Visited countries · ${state.visitedCount}/${state.totalCountries}',
                          style: theme.textTheme.labelLarge,
                        ),
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: state.visitedCount / state.totalCountries,
                              minHeight: 6,
                              backgroundColor: cs.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                cs.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final code in MapConfig.seaCountries)
                                FilterChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    countryNames[code] ?? code,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  selected: state.visitedCountries.contains(
                                    code,
                                  ),
                                  selectedColor: cs.primary,
                                  labelStyle: TextStyle(
                                    color: state.visitedCountries.contains(code)
                                        ? cs.onPrimary
                                        : cs.onSurface,
                                  ),
                                  shape: const StadiumBorder(),
                                  onSelected: (_) => state.toggleVisited(code),
                                ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              icon: const Icon(Icons.copy_rounded, size: 15),
                              label: const Text('Copy badge'),
                              onPressed: () async {
                                final names = [
                                  for (final code in MapConfig.seaCountries)
                                    if (state.visitedCountries.contains(code))
                                      countryNames[code] ?? code,
                                ];
                                final badge =
                                    'Odyssey Southeast Asia: ${state.visitedCount}/${state.totalCountries} countries visited'
                                    '${names.isEmpty ? '' : ' (${names.join(', ')})'}';
                                await Clipboard.setData(
                                  ClipboardData(text: badge),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Visited countries badge copied',
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      ExpansionTile(
                        dense: true,
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          'Nearby spots (${nearby.length})',
                          style: theme.textTheme.labelLarge,
                        ),
                        children: [
                          if (nearby.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Save pins or capture photos to see nearby spots (straight-line, no API).',
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          else
                            for (final item in nearby.take(6))
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '~${(item.metres / 1000).toStringAsFixed(1)} km straight-line',
                                ),
                                trailing: Wrap(
                                  spacing: 2,
                                  children: [
                                    if (!item.saved)
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Save to trip / wishlist',
                                        icon: const Icon(
                                          Icons.bookmark_add_outlined,
                                          size: 18,
                                        ),
                                        onPressed: () async {
                                          await data.savePin(
                                            MapPin(
                                              id: 'wish:${DateTime.now().microsecondsSinceEpoch}',
                                              name: item.title,
                                              point: item.point,
                                            ),
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Saved to trip / wishlist',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Get directions',
                                      icon: const Icon(
                                        Icons.directions_outlined,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        onClose();
                                        planner.setEndpoint(
                                          false,
                                          RouteEndpoint(item.title, item.point),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                onTap: () {
                                  onClose();
                                  controller.move(item.point, 14);
                                },
                              ),
                        ],
                      ),
                      if (onAbout != null)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.info_outline_rounded),
                          title: const Text('About this map'),
                          onTap: onAbout,
                        ),
                    ],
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

class _NearbyItem {
  const _NearbyItem({
    required this.title,
    required this.subtitle,
    required this.point,
    required this.metres,
    required this.saved,
  });
  final String title;
  final String subtitle;
  final LatLng point;
  final double metres;
  final bool saved;
}

/// A clear, labelled tool at the top of the panel.
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(44)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 10),
      ),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
    );
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return filled
        ? FilledButton.icon(
            style: style,
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: text,
          )
        : OutlinedButton.icon(
            style: style,
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: text,
          );
  }
}
