import 'package:flutter/material.dart';
import '../models/offline_place.dart';
import '../services/offline_assets.dart';
import '../services/offline_place_index.dart';
import 'search_filters.dart';
import 'map_style.dart';

/// Shared local search for host story/trip location pickers.
Future<OfflinePlace?> searchOdysseyPlace(BuildContext context) =>
    showModalBottomSheet<OfflinePlace>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _PlacePicker(),
    );

class _PlacePicker extends StatefulWidget {
  const _PlacePicker();
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  late final Future<OfflinePlaceIndex> _index = OfflineAssets.open().then(
    OfflinePlaceIndex.new,
  );
  List<OfflinePlace> _results = [];
  String? _error;
  bool _busy = false;
  int _request = 0;
  String _query = '';
  String? _country, _category;
  void _filter(String value) {
    if (value == 'clear') {
      _country = null;
      _category = null;
    } else if (value.startsWith('country:')) {
      _country = value.substring(8);
    } else {
      _category = value.substring(9);
    }
    _search(_query);
  }

  Future<void> _search(String query) async {
    _query = query;
    final ticket = ++_request;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final index = await _index;
      final found = await index.search(
        query,
        country: _country,
        category: _category,
      );
      if (mounted && ticket == _request) setState(() => _results = found);
    } on Object {
      if (mounted && ticket == _request) {
        setState(() => _error = 'Local search is unavailable. Try again.');
      }
    } finally {
      if (mounted && ticket == _request) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _request++;
    _index.then((index) => index.release(), onError: (Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 16,
    ),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Search locations',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  autofocus: true,
                  onChanged: _search,
                  decoration: mapFieldDecoration(
                    context,
                    hint: 'City or place name',
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
              ),
              SearchFilters(
                country: _country,
                category: _category,
                onChanged: _filter,
              ),
            ],
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!),
          Expanded(
            child: ListView(
              children: [
                if (_results.isEmpty && !_busy)
                  const ListTile(
                    title: Text(
                      'Search downloaded names, or close to pin manually.',
                    ),
                  ),
                for (final p in _results)
                  ListTile(
                    title: Text(p.name),
                    subtitle: Text('${p.category} · ${p.countryName}'),
                    onTap: () => Navigator.pop(context, p),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
