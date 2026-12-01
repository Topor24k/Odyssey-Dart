import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../models/map_pin.dart';

class MapPinLayer extends StatelessWidget {
  const MapPinLayer({
    super.key,
    required this.pins,
    required this.onTap,
    this.candidate,
  });
  final List<MapPin> pins;
  final MapPin? candidate;
  final ValueChanged<MapPin> onTap;

  @override
  Widget build(BuildContext context) => MarkerLayer(
    markers: [
      for (final pin in [
        ...pins,
        if (candidate != null && !pins.any((pin) => pin.id == candidate!.id))
          candidate!,
      ])
        Marker(
          point: pin.point,
          width: 44,
          height: 48,
          alignment: Alignment.topCenter,
          child: Semantics(
            button: true,
            label: pin.name.isEmpty ? 'New map pin' : 'Saved pin: ${pin.name}',
            child: Tooltip(
              message: pin.name.isEmpty ? 'New map pin' : pin.name,
              child: GestureDetector(
                onTap: () => onTap(pin),
                child: Icon(
                  Icons.location_on,
                  size: 42,
                  color: pin.id.isEmpty
                      ? Theme.of(context).colorScheme.tertiary
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
