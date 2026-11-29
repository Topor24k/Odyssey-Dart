import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/map_bits.dart';
import '../../widgets/photo.dart';
import '../../widgets/photo_tools.dart';
import '../../widgets/ui.dart';
import '../shared/interactions.dart';
import '../shared/safety.dart';
import 'plan_sheets.dart';

export 'plan_sheets.dart' show documentPlanDay, showNewPlan;

/// One plan: its route on a map and its days of stops.
///
/// Your own plan can be changed freely — dates, days, stops — until you
/// post it. Each day can be written up from its date on, and the plan can
/// be posted once the last day has come. Someone else's posted plan is for
/// reading, reacting to and copying.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final plan = store.plan(planId);
        if (plan == null) return const Scaffold();
        final mine = plan.authorId == 'me';
        final editable = mine && !plan.posted;
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 220,
                backgroundColor: AppColors.canvas,
                surfaceTintColor: Colors.transparent,
                systemOverlayStyle: SystemUiOverlayStyle.light,
                automaticallyImplyLeading: false,
                leading: Padding(
                  padding: const EdgeInsets.all(4),
                  child: RoundIconButton(
                    icon: Icons.arrow_back,
                    tooltip: 'Back',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
                actions: [
                  if (editable)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: RoundIconButton(
                        icon: Icons.edit_outlined,
                        tooltip: 'Edit trip details',
                        onTap: () => showEditPlan(context, plan),
                      ),
                    ),
                  if (mine)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
                      child: RoundIconButton(
                        icon: Icons.delete_outline,
                        tooltip: 'Delete plan',
                        onTap: () => _delete(context, plan),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
                      child: RoundIconButton(
                        icon: Icons.more_horiz_rounded,
                        tooltip: 'More: report or block',
                        onTap: () => showPostMenu(context, plan),
                      ),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Hero(
                    tag: 'plan-${plan.id}',
                    child: PhotoImage(plan.cover),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverList.list(
                  children: [
                    _Header(plan: plan, editable: editable),
                    const SizedBox(height: 16),
                    if (mine) _Status(plan: plan),
                    if (mine) const SizedBox(height: 16),
                    _RouteMap(plan: plan),
                    const SizedBox(height: 24),
                    for (var i = 0; i < plan.days.length; i++)
                      _DayCard(plan: plan, index: i, editable: editable),
                    if (editable)
                      OutlinedButton.icon(
                        onPressed: () {
                          store.addDay(plan.id);
                          toast(
                            context,
                            'Day ${plan.days.length + 1} added — '
                            '${dayLabel(plan.dateOf(plan.days.length))}.',
                          );
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Add a day'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.ink,
                          minimumSize: const Size.fromHeight(52),
                          side: BorderSide(color: AppColors.line),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    if (plan.posted) ...[
                      const SizedBox(height: 8),
                      PostActions(post: plan),
                    ],
                    SizedBox(height: MediaQuery.paddingOf(context).bottom + 32),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: mine
              ? (plan.posted ? null : _PostBar(plan: plan))
              : _CopyBar(plan: plan),
        );
      },
    );
  }

  Future<void> _delete(BuildContext context, TripPlan plan) async {
    final ok = await confirmAction(
      context,
      title: 'Delete this plan?',
      body: plan.posted
          ? '“${plan.title}” will be removed from Home, the map and your '
                'Plans.'
          : '“${plan.title}” and everything you wrote for its days will be '
                'deleted.',
      action: 'Delete',
    );
    if (!ok || !context.mounted) return;
    final store = AppStore.instance;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    final removed = store.deletePlan(plan.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Plan deleted.'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.accent,
            onPressed: () {
              if (removed != null) store.restorePlan(removed);
            },
          ),
        ),
      );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.plan, required this.editable});

  final TripPlan plan;
  final bool editable;

  Future<void> _moveDates(BuildContext context) async {
    final store = AppStore.instance;
    final before = plan.start;
    final picked = await showDatePicker(
      context: context,
      initialDate: plan.start,
      firstDate: store.today.subtract(const Duration(days: 365)),
      lastDate: store.today.add(const Duration(days: 730)),
      helpText: 'Move Day 1 to…',
    );
    if (picked == null || !context.mounted) return;
    store.movePlanStart(plan.id, picked);
    toast(
      context,
      'Trip moved to ${dayLabel(picked)}. Every day moved with it.',
      action: SnackBarAction(
        label: 'Undo',
        textColor: AppColors.accent,
        onPressed: () => store.movePlanStart(plan.id, before),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final people = [
      store.person(plan.authorId),
      for (final id in plan.companionIds) store.person(id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            plan.title,
            style: OdysseyType.display(
              32,
              color: AppColors.ink,
              weight: FontWeight.w600,
              height: 1.08,
            ),
          ),
        ),
        if (plan.summary.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            plan.summary,
            style: OdysseyType.display(
              18,
              color: AppColors.body,
              italic: true,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            AvatarStack(people, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                people
                    .map((p) => p.id == 'me' ? 'You' : p.firstName)
                    .join(', '),
                style: OdysseyType.sans(14, color: AppColors.body),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.l),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: AppCard(
                  color: AppColors.surface2,
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stops',
                        style: OdysseyType.sans(13, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      StatNumber(
                        '${plan.stops.length}',
                        unit: 'pins',
                        size: 44,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: AppCard(
                  color: AppColors.inkCard,
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Length',
                        style: OdysseyType.sans(
                          13,
                          color: AppColors.onInkCard,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      StatNumber(
                        '${plan.days.length}',
                        unit: plan.days.length == 1 ? 'day' : 'days',
                        size: 44,
                        color: AppColors.onInkCard,
                        unitColor: AppColors.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.m),
        Row(
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppColors.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${dayLabel(plan.start)} – ${dayLabel(plan.end)} · '
                '${plan.days.length} ${plan.days.length == 1 ? 'day' : 'days'} · '
                '${plan.stops.length} stops',
                style: OdysseyType.sans(14, color: AppColors.ink),
              ),
            ),
            if (editable)
              TextButton(
                onPressed: () => _moveDates(context),
                style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                child: Text(
                  'Move dates',
                  style: OdysseyType.sans(
                    14,
                    color: AppColors.ink,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        if (plan.copiedFrom != null && !plan.posted) ...[
          const SizedBox(height: 4),
          Text(
            'Copied from ${store.person(store.plan(plan.copiedFrom!)?.authorId ?? 'me').firstName}\'s plan. '
            'Make it yours.',
            style: OdysseyType.sans(13, color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}

/// Where your plan stands and the one thing to do next.
class _Status extends StatelessWidget {
  const _Status({required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final written = plan.days.where((d) => d.documented).length;
    final (icon, text) = switch (plan.stage(now)) {
      PlanStage.upcoming => (
        Icons.event_available_outlined,
        'Starts ${relativeDay(plan.start).toLowerCase()}. Change anything — '
            'stops, days, dates — until you post it.',
      ),
      PlanStage.travelling => (
        Icons.hiking_rounded,
        'You\'re on Day ${DateUtils.dateOnly(now).difference(plan.dateOf(0)).inDays + 1}. '
            'Write each day up as it ends.',
      ),
      PlanStage.travelled => (
        Icons.flight_land_rounded,
        'You\'re back. $written of ${plan.days.length} days written up. Post '
            'it when you\'re happy — after that it can\'t be changed.',
      ),
      PlanStage.posted => (
        Icons.public,
        'Posted ${agoPhrase(plan.postedAt)}. Posted plans '
            'can\'t be changed.',
      ),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.sageInk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.stage(now).label,
                  style: OdysseyType.sans(
                    14,
                    color: AppColors.ink,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: OdysseyType.sans(
                    13.5,
                    color: AppColors.body,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The plan's stops on a map, numbered in order and joined by the route.
class _RouteMap extends StatefulWidget {
  const _RouteMap({required this.plan});

  final TripPlan plan;

  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap> {
  final _map = MapController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  CameraFit? _fit(List<LatLng> points) {
    if (points.isEmpty) return null;
    if (points.length == 1) return null;
    return CameraFit.coordinates(
      coordinates: points,
      padding: const EdgeInsets.all(36),
      maxZoom: 12,
    );
  }

  @override
  void didUpdateWidget(_RouteMap old) {
    super.didUpdateWidget(old);
    final points = [for (final s in widget.plan.stops) s.point];
    final fit = _fit(points);
    if (fit != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _map.fitCamera(fit);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.plan.stops;
    final points = [for (final s in stops) s.point];
    if (points.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.tile,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          'Your route appears here as you pin stops.',
          textAlign: TextAlign.center,
          style: OdysseyType.sans(14, color: AppColors.body),
        ),
      );
    }
    return Semantics(
      label: 'Map of the route with ${stops.length} stops',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 240,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCameraFit: _fit(points),
                  initialCenter: insideSea(points.first),
                  initialZoom: 10,
                  minZoom: seaMinZoom,
                  maxZoom: 17,
                  cameraConstraint: seaConstraint,
                  backgroundColor: mapWater,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                  ),
                ),
                children: [
                  const PosterTiles(),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: points,
                        strokeWidth: 3,
                        color: AppColors.ink,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      for (var i = 0; i < stops.length; i++)
                        Marker(
                          point: stops[i].point,
                          width: 28,
                          height: 28,
                          child: StopPin(number: i + 1),
                        ),
                    ],
                  ),
                ],
              ),
              const Positioned(left: 6, bottom: 6, child: MapCredit()),
            ],
          ),
        ),
      ),
    );
  }
}

/// A day: its date, stops in time order, and its write-up once it's done.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.plan,
    required this.index,
    required this.editable,
  });

  final TripPlan plan;
  final int index;
  final bool editable;

  int get _firstNumber {
    var n = 1;
    for (var i = 0; i < index; i++) {
      n += plan.days[i].stops.length;
    }
    return n;
  }

  void _menu(BuildContext context, String action) {
    final store = AppStore.instance;
    switch (action) {
      case 'up':
        store.moveDay(plan.id, index, index - 1);
        toast(context, 'Moved to Day $index. The dates followed.');
      case 'down':
        store.moveDay(plan.id, index, index + 1);
        toast(context, 'Moved to Day ${index + 2}. The dates followed.');
      case 'remove':
        final days = plan.days;
        final removedPlan = plan;
        store.removeDay(plan.id, index);
        toast(
          context,
          'Day ${index + 1} removed${days[index].stops.isEmpty ? '' : ' with its stops'}.',
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.accent,
            onPressed: () => store.restorePlan(removedPlan),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = plan.days[index];
    final date = plan.dateOf(index);
    final now = DateTime.now();
    final canWrite =
        plan.authorId == 'me' && !plan.posted && plan.canDocument(index, now);
    final isToday = DateUtils.isSameDay(date, now);
    final first = _firstNumber;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: 'Day ${index + 1}  ',
                      style: OdysseyType.display(
                        24,
                        color: AppColors.ink,
                        weight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: isToday
                              ? 'Today · ${dayLabel(date)}'
                              : dayLabel(date),
                          style: OdysseyType.sans(
                            13.5,
                            color: isToday
                                ? AppColors.sageInk
                                : AppColors.muted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (editable)
                  PopupMenuButton<String>(
                    tooltip: 'Day ${index + 1} options',
                    icon: Icon(Icons.more_vert, color: AppColors.body),
                    onSelected: (a) => _menu(context, a),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'up',
                        enabled: index > 0,
                        child: const ListTile(
                          leading: Icon(Icons.arrow_upward),
                          title: Text('Move day earlier'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'down',
                        enabled: index < plan.days.length - 1,
                        child: const ListTile(
                          leading: Icon(Icons.arrow_downward),
                          title: Text('Move day later'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'remove',
                        enabled: plan.days.length > 1,
                        child: ListTile(
                          leading: Icon(
                            Icons.delete_outline,
                            color: AppColors.alert,
                          ),
                          title: Text(
                            'Remove day',
                            style: OdysseyType.sans(15, color: AppColors.alert),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  const SizedBox(height: 48),
              ],
            ),
            if (day.stops.isEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 12, bottom: 4),
                child: Text(
                  editable
                      ? 'No stops yet. Add the first place you\'ll go.'
                      : 'A free day.',
                  style: OdysseyType.sans(14, color: AppColors.muted),
                ),
              ),
            for (var i = 0; i < day.stops.length; i++)
              _StopRow(
                stop: day.stops[i],
                number: first + i,
                onTap: editable
                    ? () => showStopEditor(
                        context,
                        plan,
                        index,
                        stop: day.stops[i],
                      )
                    : null,
              ),
            if (editable)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => showStopEditor(context, plan, index),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: Text(
                    'Add a stop',
                    style: OdysseyType.sans(
                      14,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            if (day.documented) ...[
              const Divider(height: 20),
              if (day.photos.isNotEmpty) ...[
                PhotoGallery(day.photos, height: 110),
                const SizedBox(height: 10),
              ],
              if (day.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    day.note,
                    style: OdysseyType.display(
                      18,
                      color: AppColors.ink,
                      height: 1.5,
                    ),
                  ),
                ),
            ],
            if (canWrite)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 12),
                child: day.documented
                    ? TextButton.icon(
                        onPressed: () =>
                            documentPlanDay(context, plan.id, index),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit write-up'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.ink,
                          minimumSize: const Size(48, 48),
                        ),
                      )
                    : AppButton(
                        label: 'Write up Day ${index + 1}',
                        icon: Icons.edit_note_rounded,
                        onPressed: () =>
                            documentPlanDay(context, plan.id, index),
                      ),
              )
            else if (editable && !day.documented)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 12),
                child: Row(
                  children: [
                    Icon(Icons.schedule, size: 16, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'You can write this day up from ${dayLabel(date)}.',
                        style: OdysseyType.sans(13, color: AppColors.muted),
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
}

class _StopRow extends StatelessWidget {
  const _StopRow({required this.stop, required this.number, this.onTap});

  final Stop stop;
  final int number;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final time = timeLabel(
      DateTime(2000, 1, 1, stop.minutes ~/ 60, stop.minutes % 60),
    );
    return Semantics(
      button: onTap != null,
      label:
          'Stop $number, ${stop.name}, $time${onTap != null ? '. Tap to edit' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              SizedBox(width: 28, height: 28, child: StopPin(number: number)),
              const SizedBox(width: 12),
              SizedBox(
                width: 72,
                child: Text(
                  time,
                  style: OdysseyType.sans(
                    13.5,
                    color: AppColors.muted,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  stop.name,
                  style: OdysseyType.sans(
                    15,
                    color: AppColors.ink,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
              if (onTap != null)
                Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.chevron_right, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Post your plan, once you've travelled it.
class _PostBar extends StatelessWidget {
  const _PostBar({required this.plan});

  final TripPlan plan;

  Future<void> _post(BuildContext context) async {
    final undocumented = plan.days.where((d) => !d.documented).length;
    final ok = await confirmAction(
      context,
      title: 'Post this plan?',
      body: [
        'It goes on Home and the map, where others can follow or copy your '
            'route.',
        if (undocumented > 0)
          '$undocumented ${undocumented == 1 ? 'day isn\'t' : 'days aren\'t'} '
              'written up yet.',
        'After posting, the plan can\'t be changed.',
      ].join(' '),
      action: 'Post',
      destructive: false,
    );
    if (!ok || !context.mounted) return;
    HapticFeedback.mediumImpact();
    AppStore.instance.postPlan(plan.id);
    toast(context, 'Posted. It\'s on Home and the map.');
  }

  @override
  Widget build(BuildContext context) {
    final can = plan.canPost(DateTime.now());
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.canvas,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: PrimaryButton(
            label: 'Post this plan',
            icon: Icons.public,
            disabledLabel:
                'You can post after your last day, ${dayLabel(plan.end)}',
            onPressed: can ? () => _post(context) : null,
          ),
        ),
      ),
    );
  }
}

/// Copy someone's plan into yours.
class _CopyBar extends StatelessWidget {
  const _CopyBar({required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.canvas,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: PrimaryButton(
            label: 'Copy this plan',
            icon: Icons.content_copy_rounded,
            onPressed: () => copyPlanToMine(context, plan.id),
          ),
        ),
      ),
    );
  }
}
