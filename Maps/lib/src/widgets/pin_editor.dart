import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/map_pin.dart';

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
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existing == null ? 'Pin this place' : 'Edit saved pin',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            '${widget.point.latitude.toStringAsFixed(5)}, '
            '${widget.point.longitude.toStringAsFixed(5)}',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Place name',
              hintText: 'Give this pin a name',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter a name for this pin.'
                : null,
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.bookmark_add_outlined),
            label: const Text('Save pin'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          const Text(
            'Saved on this device. No internet connection needed.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
