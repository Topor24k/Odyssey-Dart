import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../screens/odyssey_map_screen.dart';
import '../services/map_location.dart';
import '../services/pin_repository.dart';
import '../models/sea_region.dart';
import '../routing/routing_provider.dart';

class GetDirectionsButton extends StatefulWidget {
  const GetDirectionsButton(
    this.destination, {
    super.key,
    this.label,
    this.location,
    this.assetBundle,
    this.pinRepository,
    this.routingProvider,
  });
  final LatLng destination;
  final String? label;
  final MapLocation? location;
  final AssetBundle? assetBundle;
  final PinRepository? pinRepository;
  final RoutingProvider? routingProvider;
  @override
  State<GetDirectionsButton> createState() => _GetDirectionsButtonState();
}

class _GetDirectionsButtonState extends State<GetDirectionsButton> {
  bool _busy = false;
  Future<void> _open() async {
    setState(() => _busy = true);
    final origin = await (widget.location ?? DeviceMapLocation.shared)
        .current();
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Directions')),
          body: OdysseyMapScreen(
            initialDestination: RouteEndpoint(
              widget.label ?? 'Destination',
              widget.destination,
            ),
            initialOrigin: origin != null && odysseySeaBounds.contains(origin)
                ? RouteEndpoint('Your location', origin)
                : null,
            assetBundle: widget.assetBundle,
            pinRepository: widget.pinRepository,
            routingProvider: widget.routingProvider,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: _busy ? null : _open,
    icon: _busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.directions),
    label: const Text('Get directions'),
  );
}

class DistanceChip extends StatefulWidget {
  const DistanceChip(this.destination, {super.key, this.label, this.location});
  final LatLng destination;
  final String? label;
  final MapLocation? location;
  @override
  State<DistanceChip> createState() => _DistanceChipState();
}

class _DistanceChipState extends State<DistanceChip> {
  late final _position = (widget.location ?? DeviceMapLocation.shared).current(
    requestPermission: false,
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<LatLng?>(
    future: _position,
    builder: (context, snapshot) => ActionChip(
      avatar: const Icon(Icons.near_me_outlined, size: 16),
      label: Text(
        snapshot.data == null
            ? 'Distance from you'
            : '~${(haversineMetres(snapshot.data!, widget.destination) / 1000).toStringAsFixed(1)} km away',
      ),
      onPressed: () async {
        final origin = await (widget.location ?? DeviceMapLocation.shared)
            .current();
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Directions')),
              body: OdysseyMapScreen(
                initialDestination: RouteEndpoint(
                  widget.label ?? 'Destination',
                  widget.destination,
                ),
                initialOrigin:
                    origin != null && odysseySeaBounds.contains(origin)
                    ? RouteEndpoint('Your location', origin)
                    : null,
              ),
            ),
          ),
        );
      },
    ),
  );
}
