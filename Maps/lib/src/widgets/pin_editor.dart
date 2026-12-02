import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/map_pin.dart';
import '../services/map_cloud.dart';
import 'map_style.dart';

Future<MapPin?> editMapPin(
  BuildContext context, {
  required LatLng point,
  String name = '',
  String country = '',
  String? placeId,
  MapPin? existing,
}) => showModalBottomSheet<MapPin>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _PinEditor(
    point: point,
    name: name,
    country: country,
    placeId: placeId,
    existing: existing,
  ),
);

class _PinEditor extends StatefulWidget {
  const _PinEditor({
    required this.point,
    required this.name,
    required this.country,
    this.placeId,
    this.existing,
  });
  final LatLng point;
  final String name;
  final String country;
  final String? placeId;
  final MapPin? existing;
  @override
  State<_PinEditor> createState() => _PinEditorState();
}

class _PinEditorState extends State<_PinEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.existing?.name ?? widget.name,
  );
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop(
      MapPin(
        id:
            widget.existing?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        name: _name.text.trim(),
        point: widget.point,
        country: widget.country,
        placeId: widget.placeId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final where = [
      if (widget.country.isNotEmpty) widget.country,
      '${widget.point.latitude.toStringAsFixed(4)}, '
          '${widget.point.longitude.toStringAsFixed(4)}',
    ].join(' · ');
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MapSheetHeader(
              title: widget.existing == null
                  ? 'Save this place'
                  : 'Edit saved place',
              note: where,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              autofocus: widget.existing == null && widget.name.isEmpty,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: mapFieldDecoration(
                context,
                label: 'Name',
                hint: 'e.g. Sunrise viewpoint',
                prefixIcon: const Icon(Icons.bookmark_outline_rounded),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Give this place a name.'
                  : null,
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: _save,
                    icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                    label: const Text('Save'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              MapCloud.current != null
                  ? 'Saved to your account, in your saved places.'
                  : 'Saved on this phone, in your saved places.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
