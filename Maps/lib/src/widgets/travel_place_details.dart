import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/travel_place.dart';

enum TravelPlaceAction { save, from, to }

Future<TravelPlaceAction?> showTravelPlace(
  BuildContext context,
  TravelPlace item,
) {
  if (MediaQuery.sizeOf(context).width >= 1000) {
    return showDialog<TravelPlaceAction>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (_) => Dialog(
        alignment: Alignment.centerLeft,
        insetPadding: const EdgeInsets.fromLTRB(16, 160, 16, 100),
        child: SizedBox(width: 360, child: _PlaceContent(item: item)),
      ),
    );
  }
  return showModalBottomSheet<TravelPlaceAction>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SafeArea(child: _PlaceContent(item: item)),
  );
}

class _PlaceContent extends StatelessWidget {
  const _PlaceContent({required this.item});
  final TravelPlace item;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(travelIcon(item.category), size: 22),
              const Spacer(),
              IconButton(
                tooltip: 'Close place',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Text(
            item.place.name,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text('${item.typeLabel} · ${item.place.countryName}'),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, TravelPlaceAction.to),
            icon: const Icon(Icons.directions_walk),
            label: const Text('Directions here'),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, TravelPlaceAction.save),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Save place'),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () =>
                      Navigator.pop(context, TravelPlaceAction.from),
                  child: const Text('Use as start'),
                ),
              ),
            ],
          ),
          ExpansionTile(
            title: const Text('Details'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 12),
            children: [
              SelectableText(
                '${item.place.point.latitude.toStringAsFixed(5)}, ${item.place.point.longitude.toStringAsFixed(5)}',
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text:
                          '${item.place.point.latitude}, ${item.place.point.longitude}',
                    ),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Coordinates copied')),
                    );
                  }
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy coordinates'),
              ),
              const Text(
                'Source: GeoNames snapshot. Opening hours, access and facilities are not verified.',
              ),
              const SizedBox(height: 8),
              SelectableText(item.sourceUrl),
            ],
          ),
        ],
      ),
    ),
  );
}

IconData travelIcon(String category) => switch (category) {
  'Nature' => Icons.park_outlined,
  'Culture' => Icons.museum_outlined,
  'Transport' => Icons.directions_transit_outlined,
  'Health' => Icons.local_hospital_outlined,
  'Camping' => Icons.forest_outlined,
  'Markets' => Icons.storefront_outlined,
  _ => Icons.place_outlined,
};
