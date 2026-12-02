import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../data/place_search.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/map_bits.dart';
import '../../widgets/place_search_bar.dart';
import '../../widgets/ui.dart';

/// Where something happened: a point on the map and what you call it.
class PinnedPlace {
  const PinnedPlace(this.point, this.name);

  final LatLng point;
  final String name;
}

/// A full-screen map to drop one pin and name the place.
///
/// [step] and [steps] show where this sits in a longer flow, e.g. "Step 1
/// of 2" when starting a story.
Future<PinnedPlace?> pickPlace(
  BuildContext context, {
  required String title,
  String action = 'Continue',
  PinnedPlace? initial,
  LatLng? near,
  int? step,
  int? steps,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<PinnedPlace>(
      fullscreenDialog: true,
      builder: (_) => _PinPlaceScreen(
        title: title,
        action: action,
        initial: initial,
        near: near,
        step: step,
        steps: steps,
      ),
    ),
  );
}

class _PinPlaceScreen extends StatefulWidget {
  const _PinPlaceScreen({
    required this.title,
    required this.action,
    this.initial,
    this.near,
    this.step,
    this.steps,
  });

  final String title;
  final String action;
  final PinnedPlace? initial;
  final LatLng? near;
  final int? step;
  final int? steps;

  @override
  State<_PinPlaceScreen> createState() => _PinPlaceScreenState();
}

class _PinPlaceScreenState extends State<_PinPlaceScreen> {
  final _map = MapController();
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late LatLng? _point = widget.initial?.point;

  @override
  void dispose() {
    _map.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _point != null && _name.text.trim().isNotEmpty;

  void _drop(LatLng point) {
    HapticFeedback.mediumImpact();
    setState(() => _point = point);
  }

  /// A place picked in search: the pin drops on it, the map shows it up
  /// close (or a whole island or city at once), and an empty name field
  /// takes its name. The pin can still be moved by tapping the map.
  void _found(PlaceResult place) {
    _drop(place.point);
    if (_name.text.trim().isEmpty) {
      _name.text = place.name;
      setState(() {});
    }
    if (place.isArea) {
      _map.fitCamera(
        CameraFit.bounds(
          bounds: place.extent!,
          padding: const EdgeInsets.fromLTRB(32, 150, 80, 32),
          maxZoom: 16,
        ),
      );
    } else {
      _map.move(place.point, 16);
    }
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.initial?.point ?? widget.near;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.step != null)
              Text(
                'Step ${widget.step} of ${widget.steps}',
                style: OdysseyType.sans(12, color: AppColors.muted),
              ),
            Text(
              widget.title,
              style: OdysseyType.sans(
                17,
                color: AppColors.ink,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: insideSea(start ?? philippinesCenter),
                    initialZoom: start != null ? 10 : 5.2,
                    minZoom: seaMinZoom,
                    maxZoom: 17,
                    cameraConstraint: seaConstraint,
                    backgroundColor: mapWater,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    // Pins only land inside Southeast Asia, which the
                    // map covers.
                    onTap: (_, point) {
                      if (seaRegion.contains(point)) _drop(point);
                    },
                  ),
                  children: [
                    const PosterTiles(),
                    if (_point != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _point!,
                            width: 48,
                            height: 48,
                            alignment: Alignment.topCenter,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(_point),
                              tween: Tween(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.bounceOut,
                              builder: (context, t, child) =>
                                  Transform.translate(
                                    offset: Offset(0, (1 - t) * -40),
                                    child: child,
                                  ),
                              child: Icon(
                                Icons.location_on,
                                size: 48,
                                color: AppColors.foreground,
                                shadows: [
                                  Shadow(
                                    color: Color(0x55000000),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                Positioned(
                  left: 12,
                  right: 72,
                  top: 12 + 56 + 10,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _Hint(
                      key: ValueKey(_point == null),
                      done: _point != null,
                      text: _point == null
                          ? 'Tap the map where it happened. Pinch to zoom in.'
                          : 'Pinned. Tap somewhere else to move it.',
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: MapZoomControls(
                    map: _map,
                    onFit: () => _map.fitCamera(
                      CameraFit.bounds(
                        bounds: seaRegion,
                        padding: const EdgeInsets.all(24),
                      ),
                    ),
                  ),
                ),
                const Positioned(left: 8, bottom: 8, child: MapCredit()),
                // Search, drawn last so its results cover the hint.
                Positioned(
                  left: 12,
                  right: 72,
                  top: 12,
                  child: PlaceSearchBar(
                    hint: 'Search, or tap the map',
                    near: () => _map.camera.center,
                    onSelected: _found,
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SoftField(
                    controller: _name,
                    label: 'Name of the place',
                    hint: 'e.g. Kayangan Lake, Coron',
                    icon: Icons.place_outlined,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: widget.action,
                    disabledLabel: _point == null
                        ? 'Drop a pin to continue'
                        : 'Name the place to continue',
                    onPressed: _ready
                        ? () =>
                              Navigator.of(context)
                                  .pop(PinnedPlace(_point!, _name.text.trim()))
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A floating card over the map that says what to do next.
class _Hint extends StatelessWidget {
  const _Hint({super.key, required this.text, required this.done});

  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadow.e1,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: done
                  ? AppColors.accent
                  : AppColors.accent.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.touch_app_rounded,
              color: done ? AppColors.onAccent : AppColors.ink,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: OdysseyType.sans(
                13,
                color: AppColors.ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
