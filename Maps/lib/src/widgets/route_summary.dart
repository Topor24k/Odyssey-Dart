import 'package:flutter/material.dart';
import '../models/walking_route.dart';

class RouteSummary extends StatelessWidget {
  const RouteSummary({super.key, required this.route});
  final WalkingRoute route;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final km = (route.metres / 1000).toStringAsFixed(2);
    final isStraight = route.isStraightLine;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isStraight ? cs.surfaceContainerHighest : cs.secondary,
            borderRadius: BorderRadius.circular(18),
            border: isStraight ? Border.all(color: cs.outlineVariant) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isStraight
                    ? '~$km km'
                    : '${(route.seconds / 60).ceil()} min · $km km',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: isStraight ? cs.onSurface : cs.onSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (!isStraight)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Estimated arrival ${TimeOfDay.fromDateTime(DateTime.now().add(Duration(seconds: route.seconds.ceil()))).format(context)} if leaving now',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSecondary.withValues(alpha: 0.85),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (route.notice != null)
          Text(
            route.notice!,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        if (isStraight)
          Text(
            'Straight-line distance only; no road path or travel-time estimate.',
            style: theme.textTheme.bodySmall,
          ),
        if (!isStraight)
          Text(
            route.source == 'api'
                ? 'Online road route. Estimated time excludes live traffic and stops.'
                : route.mode != TravelMode.walk
                ? 'Offline demo driving route (local graph). Time excludes traffic, signals, parking and unmapped endpoint approaches. No live navigation.'
                : 'Offline demo walking route (local graph). Approximate walking time; no live conditions, elevation or turn-by-turn guidance.',
            style: theme.textTheme.bodySmall,
          ),
        if (route.startOffset > 0 || route.endOffset > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Endpoint offsets: ${route.startOffset.round()} m / ${route.endOffset.round()} m. Distance excludes these unmapped approaches.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (route.segments.isNotEmpty)
          ExpansionTile(
            title: Text(
              route.mode == TravelMode.walk
                  ? 'Walking segments'
                  : 'Driving segments',
            ),
            tilePadding: EdgeInsets.zero,
            children: [
              for (final step in route.segments)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    route.mode == TravelMode.walk
                        ? Icons.directions_walk
                        : Icons.directions_car_outlined,
                  ),
                  title: Text(step.$1),
                  trailing: Text('${step.$2.round()} m'),
                ),
            ],
          ),
      ],
    );
  }
}
