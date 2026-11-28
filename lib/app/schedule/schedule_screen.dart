import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';
import '../app_shell.dart';
import '../plans/plan_sheets.dart';
import '../routes.dart';
import '../shared/interactions.dart';

/// Your calendar, from today on. Things that have passed move to the
/// archive, where you can search them, move them if they didn't happen, or
/// put them on again. Your plans' days show here too.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

/// A row on the calendar: something you scheduled, or a day of a plan.
sealed class _Entry {
  DateTime get start;
}

class _ItemEntry extends _Entry {
  _ItemEntry(this.item);
  final ScheduleItem item;
  @override
  DateTime get start => item.start;
}

class _PlanDayEntry extends _Entry {
  _PlanDayEntry(this.plan, this.day);
  final TripPlan plan;
  final int day;
  @override
  DateTime get start {
    final stops = plan.days[day].stops;
    final date = plan.dateOf(day);
    return stops.isEmpty
        ? date
        : date.add(Duration(minutes: stops.first.minutes));
  }
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _store = AppStore.instance;
  final _search = TextEditingController();
  int _view = 0;

  bool get _archive => _view == 1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<(DateTime, List<_Entry>)> _days() {
    final today = _store.today;
    final items = _archive ? _store.archive(_search.text) : _store.upcoming;
    final byDay = <DateTime, List<_Entry>>{};
    for (final item in items) {
      byDay
          .putIfAbsent(DateUtils.dateOnly(item.start), () => [])
          .add(_ItemEntry(item));
    }
    if (_search.text.trim().isEmpty || !_archive) {
      // Plan days: 60 days ahead, or 90 back in the archive.
      for (var d = 0; d < (_archive ? 90 : 60); d++) {
        final day = _archive
            ? today.subtract(Duration(days: d + 1))
            : today.add(Duration(days: d));
        for (final (plan, i) in _store.planDaysOn(day)) {
          byDay.putIfAbsent(day, () => []).add(_PlanDayEntry(plan, i));
        }
      }
    }
    return byDay.entries.map((e) {
        final list = e.value..sort((a, b) => a.start.compareTo(b.start));
        return (e.key, list);
      }).toList()
      ..sort((a, b) => _archive ? b.$1.compareTo(a.$1) : a.$1.compareTo(b.$1));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final days = _days();
        return Scaffold(
          bottomNavigationBar: BottomAction(
            child: AppButton(
              label: 'Add to schedule',
              icon: Icons.add_rounded,
              onPressed: () => showScheduleEditor(context),
            ),
          ),
          body: CustomScrollView(
            slivers: [
              const CollapsingTitle(
                title: 'Schedule',
                subtitle: 'From today on, alone or with friends',
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedControl(
                          options: const ['Upcoming', 'Archive'],
                          selected: _view,
                          onChanged: (i) => setState(() => _view = i),
                        ),
                        if (_archive) ...[
                          const SizedBox(height: 12),
                          SoftField(
                            controller: _search,
                            hint: 'Search by name, place or friend',
                            icon: Icons.search,
                            textCapitalization: TextCapitalization.none,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              ),
              if (days.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
                    child: Text(
                      _archive
                          ? (_search.text.trim().isEmpty
                                ? 'Nothing in the archive yet.'
                                : 'Nothing matches “${_search.text.trim()}”.')
                          : 'Nothing coming up. Tap + to add something.',
                      textAlign: TextAlign.center,
                      style: OdysseyType.sans(15, color: AppColors.muted),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList.builder(
                    itemCount: days.length,
                    itemBuilder: (context, i) => Reveal(
                      key: ValueKey('${days[i].$1}-$_view'),
                      index: i,
                      child: _Day(
                        day: days[i].$1,
                        entries: days[i].$2,
                        archive: _archive,
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(height: navClearance(context)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.entries, required this.archive});

  final DateTime day;
  final List<_Entry> entries;
  final bool archive;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.isSameDay(day, DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                text: today ? 'Today  ' : '${relativeDay(day)}  ',
                style: OdysseyType.sans(
                  15,
                  color: AppColors.ink,
                  weight: FontWeight.w700,
                ),
                children: [
                  TextSpan(
                    text: dayLabel(day),
                    style: OdysseyType.sans(14, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: switch (e) {
                _ItemEntry(:final item) => _ItemCard(
                  item: item,
                  archive: archive,
                ),
                _PlanDayEntry(:final plan, :final day) => _PlanDayCard(
                  plan: plan,
                  day: day,
                ),
              },
            ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.archive});

  final ScheduleItem item;
  final bool archive;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final people = [for (final id in item.peopleIds) store.person(id)];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      onTap: () => showItemActions(context, item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              timeLabel(item.start),
              style: OdysseyType.sans(
                13.5,
                color: AppColors.ink,
                weight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: OdysseyType.sans(
                    15.5,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.place} · ${durationLabel(item.length)}',
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
                if (people.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      AvatarStack(people, size: 26),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'With ${people.map((p) => p.firstName).join(', ')}',
                          style: OdysseyType.sans(13, color: AppColors.body),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.more_horiz,
            color: AppColors.muted,
            semanticLabel: archive
                ? 'Move, repeat or delete'
                : 'Edit, move or delete',
          ),
          const SizedBox(width: 10),
        ],
      ),
    );
  }
}

class _PlanDayCard extends StatelessWidget {
  const _PlanDayCard({required this.plan, required this.day});

  final TripPlan plan;
  final int day;

  @override
  Widget build(BuildContext context) {
    final stops = plan.days[day].stops;
    return AppCard(
      color: AppColors.sage,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      onTap: () => openPlan(context, plan.id),
      child: Row(
        children: [
          Icon(Icons.route_outlined, color: AppColors.sageInk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${plan.title} · Day ${day + 1}',
                  style: OdysseyType.sans(
                    15,
                    color: AppColors.ink,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stops.isEmpty
                      ? 'No stops planned'
                      : stops.map((s) => s.name).join(' → '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(13, color: AppColors.body),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: AppColors.sageInk),
        ],
      ),
    );
  }
}

// Actions ──────────────────────────────────────────────────────────────────

/// Picks a date then a time, starting from [initial].
Future<DateTime?> _pickDateTime(
  BuildContext context, {
  required DateTime initial,
  required String help,
  DateTime? first,
}) async {
  final store = AppStore.instance;
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first ?? store.today.subtract(const Duration(days: 730)),
    lastDate: store.today.add(const Duration(days: 730)),
    helpText: help,
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

Future<void> showItemActions(BuildContext context, ScheduleItem item) {
  final store = AppStore.instance;
  final past = item.start.isBefore(store.today);
  final sameTimeToday = store.today.add(
    Duration(hours: item.start.hour, minutes: item.start.minute),
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              item.title,
              subtitle:
                  '${dayLabel(item.start)} · ${timeLabel(item.start)} · '
                  '${item.place}',
            ),
            if (item.note != null) ...[
              Text(
                item.note!,
                style: OdysseyType.sans(14, color: AppColors.body, height: 1.4),
              ),
              const SizedBox(height: 12),
            ],
            _Action(
              icon: Icons.event_repeat_outlined,
              title: past
                  ? 'Move it — it didn\'t happen'
                  : 'Move to another time',
              subtitle: 'Choose a new date and time.',
              onTap: () async {
                Navigator.of(sheet).pop();
                final when = await _pickDateTime(
                  context,
                  initial: past ? sameTimeToday : item.start,
                  help: 'Move “${item.title}” to…',
                );
                if (when == null || !context.mounted) return;
                final before = item.start;
                store.moveScheduleItem(item.id, when);
                toast(
                  context,
                  'Moved to ${dayLabel(when)}, ${timeLabel(when)}.',
                  action: SnackBarAction(
                    label: 'Undo',
                    textColor: AppColors.accent,
                    onPressed: () => store.moveScheduleItem(item.id, before),
                  ),
                );
              },
            ),
            _Action(
              icon: Icons.replay_rounded,
              title: 'Do it again',
              subtitle: 'Put a copy on a new date. This one stays.',
              onTap: () async {
                Navigator.of(sheet).pop();
                final when = await _pickDateTime(
                  context,
                  initial: sameTimeToday.add(const Duration(days: 7)),
                  help: 'Do “${item.title}” again on…',
                );
                if (when == null || !context.mounted) return;
                final copy = store.repeatScheduleItem(item.id, when);
                toast(
                  context,
                  'Added again for ${dayLabel(when)}.',
                  action: SnackBarAction(
                    label: 'Undo',
                    textColor: AppColors.accent,
                    onPressed: () => store.removeScheduleItem(copy.id),
                  ),
                );
              },
            ),
            if (!past)
              _Action(
                icon: Icons.edit_outlined,
                title: 'Edit details',
                subtitle: 'Name, place, time and who\'s coming.',
                onTap: () {
                  Navigator.of(sheet).pop();
                  showScheduleEditor(context, item: item);
                },
              ),
            _Action(
              icon: Icons.delete_outline,
              title: 'Delete',
              subtitle: 'You can undo this straight after.',
              danger: true,
              onTap: () {
                Navigator.of(sheet).pop();
                final removed = store.removeScheduleItem(item.id);
                toast(
                  context,
                  'Deleted “${item.title}”.',
                  action: SnackBarAction(
                    label: 'Undo',
                    textColor: AppColors.accent,
                    onPressed: () {
                      if (removed != null) store.addScheduleItem(removed);
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.alert : AppColors.ink;
    return ListTile(
      minTileHeight: 60,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(
        title,
        style: OdysseyType.sans(15, color: color, weight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: OdysseyType.sans(13, color: AppColors.muted),
      ),
      onTap: onTap,
    );
  }
}

/// Adds something to the schedule, or edits it.
Future<void> showScheduleEditor(BuildContext context, {ScheduleItem? item}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ItemSheet(item: item),
  );
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({this.item});

  final ScheduleItem? item;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  final _store = AppStore.instance;
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _place = TextEditingController(text: widget.item?.place ?? '');
  late DateTime _when =
      widget.item?.start ?? _store.today.add(const Duration(days: 1, hours: 9));
  late List<String> _with = [...?widget.item?.peopleIds];

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    super.dispose();
  }

  void _save() {
    final place = _place.text.trim().isEmpty
        ? 'No place set'
        : _place.text.trim();
    final existing = widget.item;
    if (existing == null) {
      _store.addScheduleItem(
        ScheduleItem(
          id: _store.newId('sc'),
          title: _title.text.trim(),
          place: place,
          start: _when,
          peopleIds: _with,
        ),
      );
    } else {
      _store
        ..removeScheduleItem(existing.id)
        ..addScheduleItem(
          existing.copyWith(
            title: _title.text.trim(),
            place: place,
            start: _when,
            peopleIds: _with,
          ),
        );
    }
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
    toast(
      context,
      existing == null ? 'Added for ${dayLabel(_when)}.' : 'Saved.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _title.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                widget.item == null ? 'Add to schedule' : 'Edit',
                subtitle: 'For a whole trip with stops, make a plan instead.',
              ),
              SoftField(
                controller: _title,
                label: 'What',
                hint: 'e.g. Sleeper bus to Hà Giang',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              SoftField(
                controller: _place,
                label: 'Where (optional)',
                hint: 'e.g. Mỹ Đình bus station',
                icon: Icons.place_outlined,
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              PickerTile(
                label: 'When',
                value: '${dayLabel(_when)} · ${timeLabel(_when)}',
                icon: Icons.schedule,
                onTap: () async {
                  final picked = await _pickDateTime(
                    context,
                    initial: _when,
                    help: 'When is it?',
                    first: _store.today,
                  );
                  if (picked != null) setState(() => _when = picked);
                },
              ),
              const SizedBox(height: 12),
              PickerTile(
                label: 'With',
                value: _with.isEmpty
                    ? 'Just me'
                    : _with.map((id) => _store.person(id).firstName).join(', '),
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
                label: widget.item == null ? 'Add to schedule' : 'Save',
                disabledLabel: 'Say what it is to continue',
                onPressed: ready ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
