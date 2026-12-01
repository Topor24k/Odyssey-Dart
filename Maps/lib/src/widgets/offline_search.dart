import 'dart:async';
import 'package:flutter/material.dart';
import '../models/offline_place.dart';
import '../services/offline_place_index.dart';
import 'search_results.dart';
import 'search_filters.dart';
import 'place_search_field.dart';

class OfflineSearch extends StatefulWidget {
  const OfflineSearch({
    super.key,
    required this.index,
    required this.onSelected,
    required this.onSavedPins,
    required this.pinCount,
  });
  final OfflinePlaceIndex index;
  final ValueChanged<OfflinePlace> onSelected;
  final VoidCallback onSavedPins;
  final int pinCount;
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

  @override
  void dispose() {
    _debounce?.cancel();
    _request++;
    _text.dispose();
    super.dispose();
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
      Material(
        color: Theme.of(context).brightness == Brightness.light
            ? Colors.white.withValues(alpha: 0.96)
            : Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
        elevation: 2,
        shape: StadiumBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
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
            ),
            Container(
              width: 1,
              height: 24,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            Tooltip(
              message: 'Saved pins (${widget.pinCount})',
              child: InkWell(
                onTap: () {
                  FocusScope.of(context).unfocus();
                  widget.onSavedPins();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Badge(
                    isLabelVisible: widget.pinCount > 0,
                    label: Text('${widget.pinCount}'),
                    child: Icon(
                      Icons.bookmarks_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurface,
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
