import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/map_pin.dart';
import '../models/offline_place.dart';
import '../services/offline_map_data.dart';
import 'pin_editor.dart';
import 'saved_pins_sheet.dart';

class MapPinActions {
  MapPinActions({
    required this.controller,
    required this.data,
    required this.alive,
    required this.onCandidate,
  });
  final MapController controller;
  final OfflineMapData data;
  final bool Function() alive;
  final ValueChanged<MapPin?> onCandidate;

  Future<void> edit(
    BuildContext context,
    LatLng point, {
    OfflinePlace? place,
    MapPin? existing,
  }) async {
    final candidate =
        existing ??
        MapPin(
          id: '',
          name: place?.name ?? '',
          point: point,
          country: place?.country ?? '',
          placeId: place?.id,
        );
    onCandidate(candidate);
    if (!data.pinsReady) {
      _message(
        context,
        'Saved-pin storage is unavailable. Retry opening the map.',
      );
      return;
    }
    final pin = await editMapPin(
      context,
      point: point,
      name: candidate.name,
      country: candidate.country,
      placeId: candidate.placeId,
      existing: candidate.id.isEmpty ? null : candidate,
    );
    if (pin == null || !alive()) return;
    try {
      await data.savePin(pin);
      if (!alive() || !context.mounted) return;
      onCandidate(null);
      _message(context, 'Pin saved on this device.');
    } on Object {
      if (alive() && context.mounted) {
        _message(context, 'This pin could not be saved. Please try again.');
      }
    }
  }

  void selectPlace(BuildContext context, OfflinePlace place) {
    controller.move(place.point, 10);
    edit(context, place.point, place: place);
  }

  Future<void> saved(BuildContext context) async {
    final pin = await showSavedPins(context, data);
    if (pin == null || !alive() || !context.mounted) return;
    controller.move(pin.point, 10);
    await edit(context, pin.point, existing: pin);
  }

  void _message(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
