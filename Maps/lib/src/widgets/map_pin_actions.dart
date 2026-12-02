import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/map_pin.dart';
import '../models/offline_place.dart';
import '../services/offline_map_data.dart';
import 'pin_editor.dart';
import 'saved_pins_sheet.dart';

/// A place picked from search or saved places, shown in the place card.
class MapPick {
  const MapPick({
    required this.name,
    required this.detail,
    required this.point,
    this.place,
    this.pin,
  });

  final String name;
  final String detail;
  final LatLng point;

  /// The search result it came from, if any.
  final OfflinePlace? place;

  /// The saved place it is, if it is one.
  final MapPin? pin;
}

class MapPinActions {
  MapPinActions({
    required this.controller,
    required this.data,
    required this.alive,
    required this.onCandidate,
    required this.onPicked,
  });
  final MapController controller;
  final OfflineMapData data;
  final bool Function() alive;
  final ValueChanged<MapPin?> onCandidate;

  /// Shows (or with `null`, hides) the place card.
  final ValueChanged<MapPick?> onPicked;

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
      onPicked(null);
      _message(context, 'Saved "${pin.name}" to your places.');
    } on Object {
      if (alive() && context.mounted) {
        _message(context, 'This pin could not be saved. Please try again.');
      }
    }
  }

  /// Goes to a search result and shows it in the place card, with a pin.
  void selectPlace(BuildContext context, OfflinePlace place) {
    controller.move(place.point, _zoomFor(place));
    onCandidate(
      MapPin(
        id: '',
        name: place.name,
        point: place.point,
        country: place.country,
      ),
    );
    onPicked(
      MapPick(
        name: place.name,
        detail: '${place.category} · ${place.countryName}',
        point: place.point,
        place: place,
      ),
    );
  }

  /// Opens saved places; the chosen one is shown in the place card.
  Future<void> saved(BuildContext context) async {
    final pin = await showSavedPins(context, data);
    if (pin == null || !alive() || !context.mounted) return;
    controller.move(pin.point, 13);
    onCandidate(null);
    onPicked(
      MapPick(
        name: pin.name,
        detail: pin.country.isNotEmpty ? 'Saved · ${pin.country}' : 'Saved',
        point: pin.point,
        pin: pin,
      ),
    );
  }

  /// Close enough to see a town, wider for a whole region.
  static double _zoomFor(OfflinePlace place) => switch (place.category) {
    'Region' => 7,
    'Settlement' => place.population > 500000 ? 11 : 13,
    _ => 14,
  };

  void _message(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
