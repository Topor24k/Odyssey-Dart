import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../theme/odyssey_theme.dart';

/// An icon for each category.
IconData categoryIcon(PostCategory c) => switch (c) {
  PostCategory.beach => Icons.beach_access_rounded,
  PostCategory.islands => Icons.sailing_rounded,
  PostCategory.mountains => Icons.terrain_rounded,
  PostCategory.nature => Icons.park_rounded,
  PostCategory.diving => Icons.scuba_diving_rounded,
  PostCategory.food => Icons.restaurant_rounded,
  PostCategory.culture => Icons.account_balance_rounded,
  PostCategory.city => Icons.location_city_rounded,
  PostCategory.festival => Icons.celebration_rounded,
  PostCategory.roadTrip => Icons.directions_car_rounded,
  PostCategory.stay => Icons.hotel_rounded,
  PostCategory.adventure => Icons.hiking_rounded,
};

/// Choose what a post is about, up to [PostCategory.most]. Picking one more
/// than that is refused with a short note rather than silently.
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<PostCategory> selected;
  final ValueChanged<List<PostCategory>> onChanged;

  void _tap(BuildContext context, PostCategory c) {
    HapticFeedback.selectionClick();
    if (selected.contains(c)) {
      onChanged([...selected]..remove(c));
      return;
    }
    if (selected.length >= PostCategory.most) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Up to ${PostCategory.most} categories. Untick one to '
              'choose another.',
            ),
          ),
        );
      return;
    }
    onChanged([...selected, c]);
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in PostCategory.values)
          _Pill(
            category: c,
            on: selected.contains(c),
            onTap: () => _tap(context, c),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.category, required this.on, required this.onTap});

  final PostCategory category;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: category.label,
      excludeSemantics: true,
      child: Material(
        color: on ? AppColors.accent : AppColors.card,
        shape: StadiumBorder(
          side: BorderSide(color: on ? AppColors.accent : AppColors.line),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  on ? Icons.check_rounded : categoryIcon(category),
                  size: 16,
                  color: on ? AppColors.onAccent : AppColors.ink,
                ),
                const SizedBox(width: 6),
                Text(
                  category.label,
                  style: OdysseyType.sans(
                    13,
                    color: on ? AppColors.onAccent : AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A post's categories as small tags, for cards and the story itself.
class CategoryTags extends StatelessWidget {
  const CategoryTags(this.categories, {super.key, this.compact = false});

  final List<PostCategory> categories;

  /// Smaller tags, for cards in a feed.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: 'Categories: ${categories.map((c) => c.label).join(', ')}',
      excludeSemantics: true,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final c in categories)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 10,
                vertical: compact ? 4 : 6,
              ),
              decoration: ShapeDecoration(
                color: AppColors.tile,
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    categoryIcon(c),
                    size: compact ? 13 : 15,
                    color: AppColors.sageInk,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    c.label,
                    style: OdysseyType.sans(
                      compact ? 12 : 13,
                      color: AppColors.sageInk,
                      weight: FontWeight.w600,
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
