import 'package:flutter/material.dart';
import '../models/map_pin.dart';
import '../services/map_cloud.dart';
import '../services/offline_map_data.dart';
import 'map_style.dart';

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

  /// Removes a saved place, with a moment to undo it.
  Future<void> _delete(MapPin pin) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.data.deletePin(pin.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Removed ${pin.name}'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => widget.data.savePin(pin),
            ),
          ),
        );
    } on Object {
      if (mounted) {
        setState(() => _problem = "This place couldn't be removed. Try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: ListenableBuilder(
        listenable: widget.data,
        builder: (context, _) {
          final pins = widget.data.pins;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: MapSheetHeader(
                  title: 'Saved places',
                  note:
                      widget.data.pinProblem ??
                      (MapCloud.current != null
                          ? 'In your account. Tap one to go there.'
                          : 'On this phone. Tap one to go there.'),
                ),
              ),
              if (_problem != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    _problem!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (pins.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Column(
                    children: [
                      Icon(
                        Icons.bookmark_border_rounded,
                        size: 40,
                        color: muted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No saved places yet',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Search for a place and tap Save, or press and hold '
                        'anywhere on the map.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: pins.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final pin = pins[index];
                      return MapSurface(
                        radius: 16,
                        child: ListTile(
                          leading: const Icon(Icons.bookmark_rounded),
                          title: Text(
                            pin.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            pin.country.isNotEmpty
                                ? pin.country
                                : '${pin.point.latitude.toStringAsFixed(3)}, '
                                      '${pin.point.longitude.toStringAsFixed(3)}',
                          ),
                          onTap: () => Navigator.of(context).pop(pin),
                          trailing: IconButton(
                            tooltip: 'Remove ${pin.name}',
                            onPressed: _busy ? null : () => _delete(pin),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
