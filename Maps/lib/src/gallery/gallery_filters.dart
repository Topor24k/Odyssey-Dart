import 'package:flutter/material.dart';
import '../models/offline_place.dart';
import 'gallery_photo.dart';

List<GalleryPhoto> filterPhotos(
  List<GalleryPhoto> photos, {
  String? country,
  String? user,
  DateTimeRange? dates,
}) => photos
    .where(
      (p) =>
          (country == null || p.country == country) &&
          (user == null || p.userId == user) &&
          (dates == null ||
              (!p.takenAt.isBefore(dates.start) &&
                  p.takenAt.isBefore(
                    DateTime(
                      dates.end.year,
                      dates.end.month,
                      dates.end.day + 1,
                    ),
                  ))),
    )
    .toList();

class GalleryFilters extends StatelessWidget {
  const GalleryFilters({
    super.key,
    required this.photos,
    required this.country,
    required this.user,
    required this.dates,
    required this.onCountry,
    required this.onUser,
    required this.onDates,
    this.userLabel,
  });
  final List<GalleryPhoto> photos;

  /// A person's name for the people filter (defaults to their id).
  final String Function(String userId)? userLabel;
  final String? country, user;
  final DateTimeRange? dates;
  final ValueChanged<String?> onCountry, onUser;
  final ValueChanged<DateTimeRange?> onDates;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final divider = Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: cs.outlineVariant,
    );

    return Material(
      color: isLight
          ? Colors.white.withValues(alpha: 0.96)
          : cs.surface.withValues(alpha: 0.96),
      elevation: 2,
      shape: StadiumBorder(side: BorderSide(color: cs.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: DropdownButtonHideUnderline(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<String>(
                isDense: true,
                hint: const Text('All countries'),
                value: country,
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All countries'),
                  ),
                  for (final c in countryNames.entries)
                    DropdownMenuItem(value: c.key, child: Text(c.value)),
                ],
                onChanged: (s) => onCountry(s == '' ? null : s),
              ),
              divider,
              DropdownButton<String>(
                isDense: true,
                hint: const Text('All users'),
                value: user,
                items: [
                  const DropdownMenuItem(value: '', child: Text('All users')),
                  for (final u in photos.map((p) => p.userId).toSet())
                    DropdownMenuItem(
                      value: u,
                      child: Text(userLabel?.call(u) ?? u),
                    ),
                ],
                onChanged: (s) => onUser(s == '' ? null : s),
              ),
              divider,
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () async {
                  final value = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                    initialDateRange: dates,
                  );
                  if (value != null) onDates(value);
                },
                child: Text(dates == null ? 'Date range' : 'Change dates'),
              ),
              if (dates != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Clear dates',
                  onPressed: () => onDates(null),
                  icon: const Icon(Icons.clear, size: 16),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
