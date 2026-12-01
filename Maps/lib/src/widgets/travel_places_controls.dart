import 'package:flutter/material.dart';
import '../models/travel_place.dart';
import '../services/travel_atlas.dart';
import '../services/offline_assets.dart';

class TravelPlacesScope extends StatefulWidget {
  const TravelPlacesScope({
    super.key,
    required this.assets,
    required this.builder,
  });
  final OfflineAssets assets;
  final Widget Function(BuildContext, TravelAtlas) builder;
  @override
  State<TravelPlacesScope> createState() => _TravelPlacesScopeState();
}

class _TravelPlacesScopeState extends State<TravelPlacesScope> {
  late final atlas = TravelAtlas(widget.assets);
  @override
  void dispose() {
    atlas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, atlas);
}

class TravelPlacesControls extends StatelessWidget {
  const TravelPlacesControls({
    super.key,
    required this.atlas,
    required this.onDirections,
  });
  final TravelAtlas atlas;
  final VoidCallback onDirections;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: atlas,
    builder: (context, _) => Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.tonalIcon(
          onPressed: onDirections,
          icon: const Icon(Icons.directions_outlined),
          label: const Text('Directions'),
        ),
        FilledButton.tonalIcon(
          onPressed: atlas.toggle,
          icon: Icon(
            atlas.enabled
                ? Icons.layers_clear_outlined
                : Icons.explore_outlined,
          ),
          label: Text(atlas.enabled ? 'Hide places' : 'Explore places'),
        ),
        if (atlas.enabled)
          Material(
            borderRadius: BorderRadius.circular(16),
            child: PopupMenuButton<String>(
              tooltip: 'Filter places',
              initialValue: atlas.category,
              onSelected: atlas.filter,
              itemBuilder: (_) => [
                for (final category in travelCategories)
                  PopupMenuItem(value: category, child: Text(category)),
              ],
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(atlas.category),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down, size: 18),
                  ],
                ),
              ),
            ),
          ),
        if (atlas.loading)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        if (atlas.enabled && atlas.error != null)
          TextButton(
            onPressed: atlas.load,
            child: const Text('Places unavailable · Retry'),
          ),
      ],
    ),
  );
}
