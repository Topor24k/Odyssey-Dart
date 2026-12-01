import 'package:flutter/material.dart';
import 'travel_place_details.dart';

/// Counts remain available to assistive technology, not painted over the map.
class DiscoveryGlyph extends StatelessWidget {
  const DiscoveryGlyph({
    super.key,
    required this.category,
    required this.grouped,
  });
  final String category;
  final bool grouped;
  @override
  Widget build(BuildContext context) {
    final baseInk = switch (category) {
      'Nature' => const Color(0xff41694d),
      'Culture' => const Color(0xff885d46),
      'Transport' => const Color(0xff466a80),
      'Health' => const Color(0xff9a4b4b),
      'Camping' => const Color(0xff66703f),
      'Markets' => const Color(0xff886c31),
      _ => Theme.of(context).colorScheme.onSurface,
    };
    final surface = Theme.of(context).colorScheme.surface;
    final ink = Theme.of(context).brightness == Brightness.dark
        ? Color.lerp(baseInk, Colors.white, .45)!
        : baseInk;
    BoxDecoration plate(Color color) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: ink.withValues(alpha: .35)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .08),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ],
    );
    return SizedBox(
      width: 34,
      height: 34,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (grouped)
            Positioned(
              left: 7,
              top: 7,
              child: Container(
                width: 26,
                height: 26,
                decoration: plate(surface),
              ),
            ),
          Positioned(
            left: 2,
            top: 2,
            child: Container(
              width: 28,
              height: 28,
              decoration: plate(
                Color.alphaBlend(ink.withValues(alpha: .08), surface),
              ),
              child: Icon(
                category == 'Mixed'
                    ? Icons.explore_outlined
                    : travelIcon(category),
                size: 17,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
