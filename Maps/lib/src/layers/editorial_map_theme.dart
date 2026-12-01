import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Editorial Sage & Slate-Teal map color grading.
/// Keeps natural land, botanical park greens, and calm slate-teal waters while
/// softening bright white/cyan glare so photo bubbles and Lime & Ink routes pop.
abstract final class EditorialMapTheme {
  static const _sageSlateLight = ColorFilter.matrix(<double>[
    0.90, 0.02, 0.00, 0, 0, // Warm matte sage-ivory land, zero harsh white glare
    0.01, 0.91, 0.01, 0, 0, // Preserves soft botanical olive-green parks
    0.00, 0.02, 0.86, 0, 2, // Softens bright cyan into calm muted slate-teal water
    0,    0,    0,    1, 0,
  ]);

  static const _sageSlateDark = ColorFilter.matrix(<double>[
    0.94, 0.01, 0.00, 0, 2, // Calm matte obsidian-sage land
    0.00, 0.96, 0.01, 0, 4, // Subtle botanical dark undertone
    0.00, 0.01, 0.94, 0, 6, // Deep slate-teal ocean
    0,    0,    0,    1, 0,
  ]);

  static TileBuilder tileBuilder({required bool dark}) =>
      (BuildContext context, Widget tileWidget, TileImage tile) =>
          ColorFiltered(
            colorFilter: dark ? _sageSlateDark : _sageSlateLight,
            child: tileWidget,
          );
}
