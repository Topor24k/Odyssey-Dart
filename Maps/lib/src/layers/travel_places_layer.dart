import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../models/travel_place.dart';
import '../services/travel_atlas.dart';
import '../widgets/discovery_glyph.dart';

class TravelPlacesLayer extends StatelessWidget {
  const TravelPlacesLayer({
    super.key,
    required this.atlas,
    required this.controller,
    required this.onSelected,
  });
  final TravelAtlas atlas;
  final MapController controller;
  final ValueChanged<TravelPlace> onSelected;
  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return ListenableBuilder(
      listenable: atlas,
      builder: (context, _) {
        final groups = <String, List<TravelPlace>>{};
        for (final item in atlas.visible(camera.visibleBounds)) {
          final pixel = camera.projectAtZoom(item.place.point);
          final cell = '${(pixel.dx / 64).floor()}/${(pixel.dy / 64).floor()}';
          (groups[cell] ??= []).add(item);
        }
        final cells = groups.values.toList()
          ..sort(
            (a, b) =>
                (camera.projectAtZoom(a.first.place.point) -
                        camera.projectAtZoom(camera.center))
                    .distanceSquared
                    .compareTo(
                      (camera.projectAtZoom(b.first.place.point) -
                              camera.projectAtZoom(camera.center))
                          .distanceSquared,
                    ),
          );
        final limit = camera.zoom < 6
            ? 24
            : camera.zoom < 9
            ? 56
            : camera.zoom < 12
            ? 100
            : 160;
        return MarkerLayer(
          markers: [
            for (final group in cells.take(limit))
              Marker(
                point: group.first.place.point,
                width: 44,
                height: 44,
                child: Tooltip(
                  message: group.length == 1
                      ? group.first.place.name
                      : 'Explore this area · ${group.length} places',
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    elevation: 0,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () async {
                        if (group.length > 1 && camera.zoom < 16) {
                          controller.move(
                            group.first.place.point,
                            (camera.zoom + 2).clamp(3, 16),
                          );
                        } else if (group.length > 1) {
                          final selected =
                              await showModalBottomSheet<TravelPlace>(
                                context: context,
                                builder: (context) => SafeArea(
                                  child: ListView(
                                    shrinkWrap: true,
                                    children: [
                                      for (final item in group)
                                        ListTile(
                                          title: Text(item.place.name),
                                          subtitle: Text(item.category),
                                          onTap: () =>
                                              Navigator.pop(context, item),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                          if (selected != null && context.mounted) {
                            onSelected(selected);
                          }
                        } else {
                          onSelected(group.first);
                        }
                      },
                      child: Center(
                        child: DiscoveryGlyph(
                          grouped: group.length > 1,
                          category:
                              group.map((p) => p.category).toSet().length > 1
                              ? 'Mixed'
                              : group.first.category,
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
