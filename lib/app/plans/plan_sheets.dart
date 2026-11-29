import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/photo.dart';
import '../../widgets/photo_tools.dart';
import '../../widgets/ui.dart';
import '../routes.dart';
import '../shared/interactions.dart';
import '../shared/pin_place_screen.dart';

/// A sheet's title and a line on what it's for.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: OdysseyType.display(
              26,
              color: AppColors.ink,
              weight: FontWeight.w600,
            ),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: OdysseyType.sans(14, color: AppColors.muted, height: 1.4),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

/// The main button at the bottom of a sheet: lime, full width. When it
/// can't be used yet, it says why.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.disabledLabel,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? disabledLabel;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => AppButton(
    label: label,
    onPressed: onPressed,
    disabledLabel: disabledLabel,
    icon: icon,
  );
}

/// A labelled field-like button, e.g. for picking a date or time.
class PickerTile extends StatelessWidget {
  const PickerTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: OdysseyType.sans(
            13,
            color: AppColors.body,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppColors.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(icon, size: 19, color: AppColors.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        value,
                        style: OdysseyType.sans(15, color: AppColors.ink),
                      ),
                    ),
                    Icon(Icons.expand_more, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Widget _sheet(BuildContext context, List<Widget> children) => Padding(
  padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
  child: SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  ),
);

String _time(int minutes) {
  final t = DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60);
  return timeLabel(t);
}

// New plan ─────────────────────────────────────────────────────────────────

/// Starts a plan: a name, when, how many days, and who's coming. Stops are
/// added on the plan itself.
Future<void> showNewPlan(BuildContext context) async {
  final plan = await showModalBottomSheet<TripPlan>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _NewPlanSheet(),
  );
  if (plan == null || !context.mounted) return;
  await openPlan(context, plan.id);
}

class _NewPlanSheet extends StatefulWidget {
  const _NewPlanSheet();

  @override
  State<_NewPlanSheet> createState() => _NewPlanSheetState();
}

class _NewPlanSheetState extends State<_NewPlanSheet> {
  final _title = TextEditingController();
  final _store = AppStore.instance;
  late DateTime _start = _store.today.add(const Duration(days: 7));
  int _days = 3;
  Photo? _cover;
  List<String> _with = [];

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _create() {
    final title = _title.text.trim();
    HapticFeedback.mediumImpact();
    final plan = _store.createPlan(
      title: title,
      start: _start,
      dayCount: _days,
      cover: _cover ?? Photos.coverFor(title),
      companionIds: _with,
    );
    Navigator.of(context).pop(plan);
  }

  @override
  Widget build(BuildContext context) {
    final ready = _title.text.trim().isNotEmpty;
    return _sheet(context, [
      const SheetHeader(
        'Plan a trip',
        subtitle:
            'Start with the basics. You\'ll pin the stops for each day '
            'next, and can change anything until you post it.',
      ),
      SoftField(
        controller: _title,
        label: 'Trip name',
        hint: 'e.g. Bohol in 3 Days',
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      PickerTile(
        label: 'Day 1 is',
        value: '${dayLabel(_start)} · ${relativeDay(_start)}',
        icon: Icons.calendar_today_outlined,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: _start,
            firstDate: _store.today.subtract(const Duration(days: 365)),
            lastDate: _store.today.add(const Duration(days: 730)),
            helpText: 'When does Day 1 start?',
          );
          if (picked != null) setState(() => _start = picked);
        },
      ),
      const SizedBox(height: 14),
      Text(
        'How many days',
        style: OdysseyType.sans(
          13,
          color: AppColors.body,
          weight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          IconButton.outlined(
            onPressed: _days > 1 ? () => setState(() => _days--) : null,
            tooltip: 'One day fewer',
            icon: const Icon(Icons.remove),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
          Expanded(
            child: Text(
              '$_days ${_days == 1 ? 'day' : 'days'} · ends ${dayLabel(_start.add(Duration(days: _days - 1)))}',
              textAlign: TextAlign.center,
              style: OdysseyType.sans(
                15,
                color: AppColors.ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
          IconButton.outlined(
            onPressed: _days < 21 ? () => setState(() => _days++) : null,
            tooltip: 'One day more',
            icon: const Icon(Icons.add),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: PickerTile(
              label: 'Cover (optional)',
              value: _cover == null ? 'Choose' : 'Chosen',
              icon: Icons.image_outlined,
              onTap: () async {
                final chosen = await showPhotoChooser(context, multiple: false);
                if (chosen != null && chosen.isNotEmpty) {
                  setState(() => _cover = chosen.first);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PickerTile(
              label: 'Travelling with',
              value: _with.isEmpty ? 'Just me' : '${_with.length} friends',
              icon: Icons.group_outlined,
              onTap: () async {
                final picked = await pickFriends(
                  context,
                  title: 'Who\'s coming?',
                  selected: _with,
                );
                if (picked != null) setState(() => _with = picked);
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      PrimaryButton(
        label: 'Create plan',
        disabledLabel: 'Name the trip to continue',
        onPressed: ready ? _create : null,
      ),
    ]);
  }
}

// Edit plan details ───────────────────────────────────────────────────────

Future<void> showEditPlan(BuildContext context, TripPlan plan) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _EditPlanSheet(plan: plan),
  );
}

class _EditPlanSheet extends StatefulWidget {
  const _EditPlanSheet({required this.plan});

  final TripPlan plan;

  @override
  State<_EditPlanSheet> createState() => _EditPlanSheetState();
}

class _EditPlanSheetState extends State<_EditPlanSheet> {
  late final _title = TextEditingController(text: widget.plan.title);
  late final _summary = TextEditingController(text: widget.plan.summary);
  late Photo _cover = widget.plan.cover;
  late List<String> _with = [...widget.plan.companionIds];

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _title.text.trim().isNotEmpty;
    return _sheet(context, [
      const SheetHeader('Trip details'),
      SoftField(
        controller: _title,
        label: 'Trip name',
        hint: 'e.g. Bohol in 3 Days',
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      SoftField(
        controller: _summary,
        label: 'One line about it (optional)',
        hint: 'e.g. Chocolate Hills, river cruise and lechon',
        minLines: 2,
        maxLines: 4,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 72,
              height: 72,
              child: PhotoImage(_cover, width: 72),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: AppColors.ink,
                shape: const StadiumBorder(),
              ),
              onPressed: () async {
                final chosen = await showPhotoChooser(context, multiple: false);
                if (chosen != null && chosen.isNotEmpty) {
                  setState(() => _cover = chosen.first);
                }
              },
              icon: const Icon(Icons.image_outlined),
              label: const Text('Change cover'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      PickerTile(
        label: 'Travelling with',
        value: _with.isEmpty
            ? 'Just me'
            : _with
                  .map((id) => AppStore.instance.person(id).firstName)
                  .join(', '),
        icon: Icons.group_outlined,
        onTap: () async {
          final picked = await pickFriends(
            context,
            title: 'Who\'s coming?',
            selected: _with,
          );
          if (picked != null) setState(() => _with = picked);
        },
      ),
      const SizedBox(height: 20),
      PrimaryButton(
        label: 'Save',
        disabledLabel: 'The trip needs a name',
        onPressed: ready
            ? () {
                AppStore.instance.editPlan(
                  widget.plan.id,
                  title: _title.text.trim(),
                  summary: _summary.text.trim(),
                  cover: _cover,
                  companionIds: _with,
                );
                Navigator.of(context).pop();
                toast(context, 'Trip details saved.');
              }
            : null,
      ),
    ]);
  }
}

// Stops ────────────────────────────────────────────────────────────────────

/// Adds a stop to a day, or edits one — its name, time, day and pin.
Future<void> showStopEditor(
  BuildContext context,
  TripPlan plan,
  int dayIndex, {
  Stop? stop,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _StopSheet(plan: plan, dayIndex: dayIndex, stop: stop),
  );
}

class _StopSheet extends StatefulWidget {
  const _StopSheet({required this.plan, required this.dayIndex, this.stop});

  final TripPlan plan;
  final int dayIndex;
  final Stop? stop;

  @override
  State<_StopSheet> createState() => _StopSheetState();
}

class _StopSheetState extends State<_StopSheet> {
  final _store = AppStore.instance;
  late final _name = TextEditingController(text: widget.stop?.name ?? '');
  late int _minutes = widget.stop?.minutes ?? _suggestedTime();
  late int _day = widget.dayIndex;
  late LatLng? _point = widget.stop?.point;

  int _suggestedTime() {
    final stops = widget.plan.days[widget.dayIndex].stops;
    if (stops.isEmpty) return 9 * 60;
    return (stops.last.minutes + 120).clamp(0, 23 * 60);
  }

  LatLng? get _nearby {
    for (final s in widget.plan.days[_day].stops.reversed) {
      return s.point;
    }
    final all = widget.plan.stops;
    return all.isEmpty ? null : all.last.point;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pin() async {
    final place = await pickPlace(
      context,
      title: 'Pin this stop',
      action: 'Use this pin',
      initial: _point == null ? null : PinnedPlace(_point!, _name.text.trim()),
      near: _nearby,
    );
    if (place == null) return;
    setState(() {
      _point = place.point;
      if (_name.text.trim().isEmpty) _name.text = place.name;
    });
  }

  void _save() {
    final stop = Stop(
      id: widget.stop?.id ?? _store.newId('st'),
      name: _name.text.trim(),
      minutes: _minutes,
      point: _point!,
    );
    if (widget.stop == null) {
      _store.addStop(widget.plan.id, _day, stop);
    } else {
      _store.saveStop(widget.plan.id, _day, stop);
    }
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
    toast(
      context,
      widget.stop == null ? 'Stop added to Day ${_day + 1}.' : 'Stop saved.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.stop != null;
    final ready = _name.text.trim().isNotEmpty && _point != null;
    return _sheet(context, [
      SheetHeader(
        editing ? 'Edit stop' : 'Add a stop',
        subtitle: 'Each stop is a pin on the plan\'s map.',
      ),
      Material(
        color: _point == null ? AppColors.card : AppColors.sage,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: _point == null ? AppColors.line : AppColors.sage,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _pin,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  _point == null
                      ? Icons.add_location_alt_outlined
                      : Icons.location_on,
                  color: _point == null ? AppColors.ink : AppColors.sageInk,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _point == null
                        ? 'Pin it on the map'
                        : 'Pinned — tap to move it',
                    style: OdysseyType.sans(
                      15,
                      color: _point == null ? AppColors.ink : AppColors.sageInk,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      SoftField(
        controller: _name,
        label: 'Name of the place',
        hint: 'e.g. Chocolate Hills, Carmen',
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: PickerTile(
              label: 'Time',
              value: _time(_minutes),
              icon: Icons.schedule,
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: _minutes ~/ 60,
                    minute: _minutes % 60,
                  ),
                );
                if (picked != null) {
                  setState(() => _minutes = picked.hour * 60 + picked.minute);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PickerTile(
              label: 'Day',
              value:
                  'Day ${_day + 1} · ${weekdayShort(widget.plan.dateOf(_day))}',
              icon: Icons.today_outlined,
              onTap: () async {
                final picked = await showModalBottomSheet<int>(
                  context: context,
                  builder: (sheet) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (var i = 0; i < widget.plan.days.length; i++)
                          ListTile(
                            minTileHeight: 52,
                            selected: i == _day,
                            selectedColor: AppColors.ink,
                            leading: Icon(
                              i == _day
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                            ),
                            title: Text('Day ${i + 1}'),
                            subtitle: Text(dayLabel(widget.plan.dateOf(i))),
                            onTap: () => Navigator.of(sheet).pop(i),
                          ),
                      ],
                    ),
                  ),
                );
                if (picked != null) setState(() => _day = picked);
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      PrimaryButton(
        label: editing ? 'Save stop' : 'Add to Day ${_day + 1}',
        disabledLabel: _point == null
            ? 'Pin it on the map to continue'
            : 'Name the place to continue',
        onPressed: ready ? _save : null,
      ),
      if (editing) ...[
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: () {
            final removed = widget.stop!;
            final day = widget.dayIndex;
            _store.removeStop(widget.plan.id, removed.id);
            Navigator.of(context).pop();
            toast(
              context,
              'Removed ${removed.name}.',
              action: SnackBarAction(
                label: 'Undo',
                textColor: AppColors.accent,
                onPressed: () => _store.addStop(widget.plan.id, day, removed),
              ),
            );
          },
          style: TextButton.styleFrom(
            foregroundColor: AppColors.alert,
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Remove this stop'),
        ),
      ],
    ]);
  }
}

// Writing up a day ─────────────────────────────────────────────────────────

/// Write up a day you've travelled: what happened, and the photos.
Future<void> documentPlanDay(
  BuildContext context,
  String planId,
  int dayIndex,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DocumentSheet(planId: planId, dayIndex: dayIndex),
  );
}

class _DocumentSheet extends StatefulWidget {
  const _DocumentSheet({required this.planId, required this.dayIndex});

  final String planId;
  final int dayIndex;

  @override
  State<_DocumentSheet> createState() => _DocumentSheetState();
}

class _DocumentSheetState extends State<_DocumentSheet> {
  final _store = AppStore.instance;
  late final TripPlan _plan = _store.plan(widget.planId)!;
  late final PlanDay _day = _plan.days[widget.dayIndex];
  late final _note = TextEditingController(text: _day.note);
  late List<Photo> _photos = [..._day.photos];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _note.text.trim().isNotEmpty || _photos.isNotEmpty;
    final stops = _day.stops.map((s) => s.name).join(', ');
    return _sheet(context, [
      SheetHeader(
        'Day ${widget.dayIndex + 1} · ${dayLabel(_plan.dateOf(widget.dayIndex))}',
        subtitle: stops.isEmpty ? _plan.title : stops,
      ),
      Text(
        'Photos',
        style: OdysseyType.sans(
          13,
          color: AppColors.body,
          weight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      PhotoStrip(
        photos: _photos,
        onChanged: (p) => setState(() => _photos = p),
      ),
      const SizedBox(height: 16),
      SoftField(
        controller: _note,
        label: 'What happened?',
        hint: 'e.g. Sunset at Panglao, then halo-halo by the beach…',
        minLines: 4,
        maxLines: 10,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 20),
      PrimaryButton(
        label: 'Save Day ${widget.dayIndex + 1}',
        disabledLabel: 'Add a line or a photo to save',
        onPressed: ready
            ? () {
                _store.documentDay(
                  widget.planId,
                  widget.dayIndex,
                  note: _note.text.trim(),
                  photos: _photos,
                );
                HapticFeedback.mediumImpact();
                Navigator.of(context).pop();
                toast(context, 'Day ${widget.dayIndex + 1} written up.');
              }
            : null,
      ),
    ]);
  }
}
