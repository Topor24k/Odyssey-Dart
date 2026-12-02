import 'package:flutter/material.dart';

/// The background of anything floating over the map.
Color mapSurfaceColor(BuildContext context) {
  final theme = Theme.of(context);
  return theme.brightness == Brightness.light
      ? Colors.white
      : Color.alphaBlend(
          Colors.white.withValues(alpha: 0.07),
          theme.colorScheme.surface,
        );
}

/// A soft card with a thin line and a gentle shadow, so the map stays the
/// focus and every panel, pill and button floating on it looks alike.
BoxDecoration mapSurfaceDecoration(
  BuildContext context, {
  double radius = 20,
  bool selected = false,
}) {
  final theme = Theme.of(context);
  final cs = theme.colorScheme;
  final light = theme.brightness == Brightness.light;
  return BoxDecoration(
    color: selected ? cs.primary : mapSurfaceColor(context),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: selected ? cs.primary : cs.outlineVariant),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: light ? 0.08 : 0.32),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

/// A floating map surface that ink can splash on.
class MapSurface extends StatelessWidget {
  const MapSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.selected = false,
  });

  final Widget child;
  final double radius;
  final bool selected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: mapSurfaceDecoration(
      context,
      radius: radius,
      selected: selected,
    ),
    child: Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

/// Text fields in map forms: filled and rounded, no underline.
InputDecoration mapFieldDecoration(
  BuildContext context, {
  String? label,
  String? hint,
  Widget? prefixIcon,
  Widget? suffixIcon,
  String? helper,
}) {
  final cs = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    // Ink, not the lime accent: lime text is hard to read on light.
    floatingLabelStyle: TextStyle(color: cs.onSurface),
    filled: true,
    fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.6),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(Colors.transparent),
    enabledBorder: border(Colors.transparent),
    focusedBorder: border(cs.onSurface, 1.5),
    errorBorder: border(cs.error),
    focusedErrorBorder: border(cs.error, 1.5),
  );
}

/// The title and note at the top of a map sheet.
class MapSheetHeader extends StatelessWidget {
  const MapSheetHeader({super.key, required this.title, this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(
            note!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ],
    );
  }
}
