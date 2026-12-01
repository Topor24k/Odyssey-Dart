import 'package:flutter/material.dart';
import '../models/map_pin.dart';
import '../services/offline_map_data.dart';

Future<MapPin?> showSavedPins(BuildContext context, OfflineMapData data) =>
    showModalBottomSheet<MapPin>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _SavedPinsSheet(data: data),
    );

class _SavedPinsSheet extends StatefulWidget {
  const _SavedPinsSheet({required this.data});
  final OfflineMapData data;
  @override
  State<_SavedPinsSheet> createState() => _SavedPinsSheetState();
}

class _SavedPinsSheetState extends State<_SavedPinsSheet> {
  String? _problem;
  bool _busy = false;
  Future<void> _delete(MapPin pin) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await widget.data.deletePin(pin.id);
    } on Object {
      if (mounted) setState(() => _problem = 'This pin could not be removed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.65,
    child: ListenableBuilder(
      listenable: widget.data,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              'Saved pins',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              widget.data.pinProblem ??
                  'Stored on this device. Tap a pin to return to it.',
            ),
          ),
          if (_problem != null)
            Padding(padding: const EdgeInsets.all(12), child: Text(_problem!)),
          Expanded(
            child: widget.data.pins.isEmpty
                ? const Center(
                    child: Text(
                      'No saved pins yet. Search or tap the map to add one.',
                    ),
                  )
                : ListView.builder(
                    itemCount: widget.data.pins.length,
                    itemBuilder: (context, index) {
                      final pin = widget.data.pins[index];
                      return ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(pin.name),
                        subtitle: Text(
                          '${pin.point.latitude.toStringAsFixed(4)}, '
                          '${pin.point.longitude.toStringAsFixed(4)}',
                        ),
                        onTap: () => Navigator.of(context).pop(pin),
                        trailing: IconButton(
                          tooltip: 'Remove ${pin.name}',
                          onPressed: _busy ? null : () => _delete(pin),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      );
                    },
                  ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Offline search covers settlements and selected landmarks. '
              'Street addresses and businesses are not complete.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    ),
  );
}
