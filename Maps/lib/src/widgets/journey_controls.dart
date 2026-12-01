import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../services/journey_trail.dart';

class JourneyControls extends StatelessWidget {
  const JourneyControls({super.key, required this.journey});
  final JourneyTrailController journey;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journey,
    builder: (context, _) {
      final cs = Theme.of(context).colorScheme;
      final isLight = Theme.of(context).brightness == Brightness.light;
      final active = journey.recording;
      return Material(
        color: active
            ? cs.primary
            : (isLight
                  ? Colors.white.withValues(alpha: 0.96)
                  : cs.surface.withValues(alpha: 0.96)),
        elevation: 1,
        shape: StadiumBorder(
          side: BorderSide(color: active ? cs.primary : cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            if (journey.recording) {
              await journey.stop();
            } else {
              await journey.start();
            }
            if (context.mounted && journey.error != null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(journey.error!)));
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  active ? Icons.stop_circle_outlined : Icons.route,
                  size: 17,
                  color: active ? cs.onPrimary : cs.onSurface,
                ),
                const SizedBox(width: 6),
                Text(
                  active ? 'Stop trail' : 'Start trail',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: active ? cs.onPrimary : cs.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class JourneyTrailLayer extends StatelessWidget {
  const JourneyTrailLayer({super.key, required this.journey});
  final JourneyTrailController journey;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journey,
    builder: (_, _) => PolylineLayer(
      polylines: [
        if (journey.points.length > 1)
          Polyline(
            points: journey.points,
            color: Colors.deepOrange,
            strokeWidth: 3,
          ),
      ],
    ),
  );
}
