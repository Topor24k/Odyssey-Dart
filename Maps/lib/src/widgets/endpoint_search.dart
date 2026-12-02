import 'package:flutter/material.dart';
import '../models/walking_route.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';
import 'search_filters.dart';
import 'map_style.dart';

Future<void> chooseEndpoint(
  BuildContext context,
  OfflineMapData data,
  RoutePlanner planner,
  bool start,
) async {
  final choice = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _EndpointSearch(data: data, start: start),
  );
  if (!context.mounted) return;
  if (choice is RouteEndpoint) planner.setEndpoint(start, choice);
  if (choice == 'map') planner.pickOnMap(start);
}

class _EndpointSearch extends StatefulWidget {
  const _EndpointSearch({required this.data, required this.start});
  final OfflineMapData data;
  final bool start;
  @override
  State<_EndpointSearch> createState() => _EndpointSearchState();
}

class _EndpointSearchState extends State<_EndpointSearch> {
  int _request = 0;
  String? _error;
  bool _busy = false;
  List<RouteEndpoint> _results = [];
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
      final values = await widget.data.places!.search(
        query,
        country: _country,
        category: _category,
      );
      if (mounted && ticket == _request) {
        setState(() {
          _results = [
            for (final p in values)
              RouteEndpoint('${p.name} · ${p.countryName}', p.point),
          ];
        });
      }
    } on Object {
      if (mounted && ticket == _request) {
        setState(() => _error = 'Search could not be opened. Try again.');
      }
    } finally {
      if (mounted && ticket == _request) setState(() => _busy = false);
    }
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
            widget.start ? 'Choose starting point' : 'Choose destination',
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
                    hint: 'Search a town or place',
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
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
              onPressed: () => Navigator.pop(context, 'map'),
              icon: const Icon(Icons.touch_app_outlined, size: 18),
              label: const Text('Pick on the map instead'),
            ),
          ),
          const SizedBox(height: 8),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!),
          Expanded(
            child: ListView(
              children: [
                for (final p in _results)
                  ListTile(
                    title: Text(p.name),
                    leading: const Icon(Icons.place_outlined),
                    onTap: () => Navigator.pop(context, p),
                  ),
                if (_results.isEmpty && !_busy)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Search by name, pick on the map, or use a saved place below.',
                    ),
                  ),
                for (final pin in widget.data.pins)
                  ListTile(
                    title: Text(pin.name),
                    subtitle: const Text('Saved on this device'),
                    leading: const Icon(Icons.bookmark_outline),
                    onTap: () => Navigator.pop(
                      context,
                      RouteEndpoint(pin.name, pin.point),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
