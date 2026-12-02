import 'dart:async';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/offline_place.dart';
import '../services/offline_place_index.dart';
import 'search_results.dart';
import 'search_filters.dart';
import 'place_search_field.dart';
import 'map_style.dart';

/// The search across the top of the map. At rest it has one button that
/// shows or hides the map's actions; while typing, a clear button and the
/// search filter instead.
class OfflineSearch extends StatefulWidget {
  const OfflineSearch({
    super.key,
    required this.index,
    required this.onSelected,
    required this.actionsOpen,
    required this.onToggleActions,
    this.onActiveChanged,
    this.near,
  });
  final OfflinePlaceIndex index;

  /// Where the map is looking, so nearer matches come first.
  final LatLng Function()? near;
  final ValueChanged<OfflinePlace> onSelected;

  /// Whether the map's actions (Directions, Gallery, Tools) are showing.
  final bool actionsOpen;
  final VoidCallback onToggleActions;

  /// Told when results start or stop showing, so the host can keep its
  /// own panels from covering them.
  final ValueChanged<bool>? onActiveChanged;
  @override
  State<OfflineSearch> createState() => _OfflineSearchState();
}

class _OfflineSearchState extends State<OfflineSearch> {
  final _text = TextEditingController();
  Timer? _debounce;
  int _request = 0;
  bool _busy = false;
  bool _showResults = false;
  String? _message;
  List<OfflinePlace> _results = [];
  String? _country, _category;

  bool _reportedActive = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _request++;
    _text.dispose();
    super.dispose();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_showResults != _reportedActive) {
      _reportedActive = _showResults;
      widget.onActiveChanged?.call(_showResults);
    }
  }

  void _changed(String query) {
    widget.index.cancel();
    _debounce?.cancel();
    final request = ++_request;
    setState(() {
      _results = [];
      _message = null;
      _busy = query.trim().runes.length >= 2;
      _showResults = query.trim().isNotEmpty;
      if (!_busy) _message = 'Type at least two characters.';
    });
    if (!_busy) return;
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final results = await widget.index.search(
          query,
          country: _country,
          category: _category,
          near: widget.near?.call(),
        );
        if (!mounted || request != _request) return;
        setState(() {
          _results = results;
          _busy = false;
        });
      } on Object {
        if (!mounted || request != _request) return;
        setState(() {
          _busy = false;
          _message = 'Search could not be read. Try typing again.';
        });
      }
    });
  }

  void _clear() {
    widget.index.cancel();
    _debounce?.cancel();
    _request++;
    _text.clear();
    setState(() {
      _showResults = false;
      _busy = false;
      _results = [];
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      MapSurface(
        radius: 99,
        child: Row(
          children: [
            Expanded(
              child: PlaceSearchField(
                controller: _text,
                onChanged: _changed,
                onClear: _clear,
                busy: _busy,
                embedded: true,
                hint: _country == null && _category == null
                    ? 'Search cities & places'
                    : 'Search ${_category ?? 'places'} · ${countryNames[_country] ?? 'all countries'}',
              ),
            ),
            Container(
              width: 1,
              height: 24,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            if (_text.text.isNotEmpty)
              SearchFilters(
                country: _country,
                category: _category,
                onChanged: (value) {
                  if (value == 'clear') {
                    _country = null;
                    _category = null;
                  } else if (value.startsWith('country:')) {
                    _country = value.substring(8);
                  } else {
                    _category = value.substring(9);
                  }
                  _changed(_text.text);
                },
              )
            else
              Tooltip(
                message: widget.actionsOpen
                    ? 'Hide map actions'
                    : 'Show map actions',
                child: Semantics(
                  button: true,
                  toggled: widget.actionsOpen,
                  child: InkWell(
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      widget.onToggleActions();
                    },
                    child: SizedBox(
                      width: 52,
                      height: 48,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        transitionBuilder: (child, animation) =>
                            RotationTransition(
                              turns: Tween(
                                begin: 0.75,
                                end: 1.0,
                              ).animate(animation),
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            ),
                        child: Icon(
                          widget.actionsOpen
                              ? Icons.close_rounded
                              : Icons.tune_rounded,
                          key: ValueKey(widget.actionsOpen),
                          size: 22,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (_showResults && !_busy) ...[
        const SizedBox(height: 6),
        OfflineSearchResults(
          results: _results,
          message: _message,
          onSelected: (place) {
            _clear();
            FocusScope.of(context).unfocus();
            widget.onSelected(place);
          },
        ),
      ],
    ],
  );
}
