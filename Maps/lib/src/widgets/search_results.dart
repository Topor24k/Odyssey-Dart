import 'package:flutter/material.dart';
import '../models/offline_place.dart';
import 'map_style.dart';

class OfflineSearchResults extends StatelessWidget {
  const OfflineSearchResults({
    super.key,
    required this.results,
    required this.onSelected,
    this.message,
  });
  final List<OfflinePlace> results;
  final ValueChanged<OfflinePlace> onSelected;
  final String? message;

  @override
  Widget build(BuildContext context) => MapSurface(
    radius: 20,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.32,
      ),
      child: results.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                message ??
                    'No places match. Check the spelling, try a nearby town, '
                        'or press and hold the map to save a spot.',
              ),
            )
          : ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: results.length,
              itemBuilder: (context, index) {
                final place = results[index];
                return ListTile(
                  dense: true,
                  title: Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${place.countryName} · ${place.category}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.north_west, size: 18),
                  onTap: () => onSelected(place),
                );
              },
            ),
    ),
  );
}
