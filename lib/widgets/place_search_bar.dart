import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../data/place_search.dart';
import '../theme/odyssey_theme.dart';

/// A search field for places, with results that drop down beneath it as
/// you type. Results near [near] (usually the map's centre) come first.
class PlaceSearchBar extends StatefulWidget {
  const PlaceSearchBar({
    super.key,
    required this.near,
    required this.onSelected,
    this.onCleared,
    this.hint = 'Search a place',
  });

  final LatLng Function() near;
  final ValueChanged<PlaceResult> onSelected;
  final VoidCallback? onCleared;
  final String hint;

  @override
  State<PlaceSearchBar> createState() => _PlaceSearchBarState();
}

class _PlaceSearchBarState extends State<PlaceSearchBar> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _wait;
  int _asked = 0; // the latest search; older answers are dropped
  List<PlaceResult> _results = const [];
  String _answered = ''; // the query [_results] answer
  bool _loading = false;
  bool _failed = false;
  bool _pickFirst = false; // the keyboard's search key was pressed

  String get _query => _text.text.trim();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed(String _) {
    _wait?.cancel();
    _pickFirst = false;
    if (_query.length < 2) {
      _asked++;
      setState(() {
        _results = const [];
        _answered = '';
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() => _loading = true);
    final q = _query;
    _wait = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  void _submitted(String _) {
    _wait?.cancel();
    final q = _query;
    if (q.length < 2) return;
    if (_answered == q && _results.isNotEmpty && !_loading) {
      _pick(_results.first);
      return;
    }
    _pickFirst = true;
    setState(() => _loading = true);
    _search(q);
  }

  Future<void> _search(String q) async {
    final id = ++_asked;
    try {
      final found = await PlaceSearch.find(q, near: widget.near());
      if (!mounted || id != _asked) return;
      setState(() {
        _results = found;
        _answered = q;
        _loading = false;
        _failed = false;
      });
      if (_pickFirst && found.isNotEmpty) _pick(found.first);
    } on Object catch (e) {
      if (!mounted || id != _asked) return;
      debugPrint('Place search failed: $e');
      setState(() {
        _results = const [];
        _answered = q;
        _loading = false;
        _failed = true;
      });
    } finally {
      if (id == _asked) _pickFirst = false;
    }
  }

  void _pick(PlaceResult place) {
    _wait?.cancel();
    _asked++;
    HapticFeedback.selectionClick();
    _text.text = place.name;
    _focus.unfocus();
    setState(() {
      _results = const [];
      _answered = '';
      _loading = false;
      _failed = false;
    });
    widget.onSelected(place);
  }

  void _clear() {
    _wait?.cancel();
    _asked++;
    _text.clear();
    setState(() {
      _results = const [];
      _answered = '';
      _loading = false;
      _failed = false;
    });
    widget.onCleared?.call();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    final q = _query;
    final showPanel =
        focused &&
        q.length >= 2 &&
        (_results.isNotEmpty || _loading || _answered == q);
    return TapRegion(
      onTapOutside: (_) => _focus.unfocus(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              shadows: AppShadow.e1,
            ),
            child: Material(
              color: AppColors.card,
              shape: StadiumBorder(
                side: BorderSide(
                  color: focused ? AppColors.foreground : AppColors.line,
                  width: focused ? 1.5 : 1,
                ),
              ),
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(
                      Icons.search_rounded,
                      color: focused ? AppColors.ink : AppColors.muted,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        onChanged: _typed,
                        onSubmitted: _submitted,
                        textInputAction: TextInputAction.search,
                        textCapitalization: TextCapitalization.words,
                        style: OdysseyType.sans(15, color: AppColors.ink),
                        cursorColor: AppColors.ink,
                        decoration: InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: widget.hint,
                          hintStyle: OdysseyType.sans(
                            15,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                    if (_loading)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.ink,
                          ),
                        ),
                      )
                    else if (_text.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear search',
                        onPressed: _clear,
                        icon: Icon(
                          Icons.close_rounded,
                          color: AppColors.ink,
                          size: 20,
                        ),
                      )
                    else
                      const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          ),
          if (showPanel) ...[
            const SizedBox(height: 8),
            _ResultsCard(
              results: _results,
              loading: _loading,
              failed: _failed,
              query: q,
              onPick: _pick,
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultsCard extends StatelessWidget {
  const _ResultsCard({
    required this.results,
    required this.loading,
    required this.failed,
    required this.query,
    required this.onPick,
  });

  final List<PlaceResult> results;
  final bool loading;
  final bool failed;
  final String query;
  final ValueChanged<PlaceResult> onPick;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (results.isNotEmpty) {
      body = ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: results.length,
        separatorBuilder: (_, _) =>
            Divider(height: 1, indent: 62, color: AppColors.line),
        itemBuilder: (context, i) =>
            _ResultRow(place: results[i], onTap: () => onPick(results[i])),
      );
    } else if (loading) {
      body = _Note(icon: Icons.search_rounded, text: 'Searching…');
    } else if (failed) {
      body = _Note(
        icon: Icons.wifi_off_rounded,
        text: 'Couldn\'t search right now. Check your internet and try again.',
      );
    } else {
      body = _Note(
        icon: Icons.travel_explore_rounded,
        text: 'No places called “$query” in Southeast Asia. Try another name.',
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadow.e1,
      ),
      child: Material(
        color: AppColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.line),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: body,
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.place, required this.onTap});

  final PlaceResult place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: Icon(
                placeIcon(place.kind),
                color: AppColors.ink,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OdysseyType.sans(
                      15,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (place.detail.isNotEmpty)
                    Text(
                      place.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OdysseyType.sans(13, color: AppColors.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(icon, color: AppColors.muted, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: OdysseyType.sans(14, color: AppColors.body),
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon for each kind of place.
IconData placeIcon(PlaceKind kind) => switch (kind) {
  PlaceKind.spot => Icons.place_rounded,
  PlaceKind.street => Icons.alt_route_rounded,
  PlaceKind.neighbourhood => Icons.home_work_rounded,
  PlaceKind.town || PlaceKind.city => Icons.location_city_rounded,
  PlaceKind.province => Icons.map_rounded,
  PlaceKind.country => Icons.flag_rounded,
  PlaceKind.nature => Icons.landscape_rounded,
  PlaceKind.water => Icons.water_rounded,
  PlaceKind.stay => Icons.hotel_rounded,
  PlaceKind.food => Icons.restaurant_rounded,
  PlaceKind.transport => Icons.directions_bus_rounded,
};
