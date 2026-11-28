import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/ui.dart';
import '../plans/plan_sheets.dart';

/// Your own travel, in numbers you made: days on the road, how many you've
/// written up, and trips you've posted. Nothing here compares you with
/// anyone else.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

/// One day you travelled, from one of your plans.
typedef _Day = ({DateTime date, bool written});

class _InsightsScreenState extends State<InsightsScreen> {
  final _store = AppStore.instance;
  int _period = 1; // This month, This year, All time

  static const _periods = ['This month', 'This year', 'All time'];

  List<_Day> _days() {
    final today = _store.today;
    return [
      for (final p in _store.myPlans)
        for (var i = 0; i < p.days.length; i++)
          if (!p.dateOf(i).isAfter(today))
            (date: p.dateOf(i), written: p.days[i].documented),
    ];
  }

  bool _inPeriod(DateTime d) {
    final t = _store.today;
    return switch (_period) {
      0 => d.year == t.year && d.month == t.month,
      1 => d.year == t.year,
      _ => true,
    };
  }

  /// Buckets for the bar chart: weeks of the month, months of the year,
  /// or years.
  ({List<String> labels, List<double> all, List<double> written}) _buckets(
    List<_Day> days,
  ) {
    final t = _store.today;
    switch (_period) {
      case 0:
        final weeks = ((DateUtils.getDaysInMonth(t.year, t.month)) / 7).ceil();
        final all = List<double>.filled(weeks, 0);
        final written = List<double>.filled(weeks, 0);
        for (final d in days) {
          final w = ((d.date.day - 1) ~/ 7).clamp(0, weeks - 1);
          all[w]++;
          if (d.written) written[w]++;
        }
        return (
          labels: [for (var i = 0; i < weeks; i++) 'Wk ${i + 1}'],
          all: all,
          written: written,
        );
      case 1:
        final all = List<double>.filled(12, 0);
        final written = List<double>.filled(12, 0);
        for (final d in days) {
          all[d.date.month - 1]++;
          if (d.written) written[d.date.month - 1]++;
        }
        return (
          labels: [for (var m = 1; m <= 12; m++) shortMonth(m).substring(0, 1)],
          all: all,
          written: written,
        );
      default:
        final years = {for (final d in days) d.date.year, t.year}.toList()
          ..sort();
        final all = [
          for (final y in years)
            days.where((d) => d.date.year == y).length.toDouble(),
        ];
        final written = [
          for (final y in years)
            days.where((d) => d.date.year == y && d.written).length.toDouble(),
        ];
        return (
          labels: [for (final y in years) '$y'],
          all: all,
          written: written,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final days = _days().where((d) => _inPeriod(d.date)).toList();
        final written = days.where((d) => d.written).length;
        final pct = days.isEmpty ? 0 : (written / days.length * 100).round();
        final trips = _store.myPlans
            .where(
              (p) => p.stage(_store.today) == PlanStage.travelled || p.posted,
            )
            .where((p) => _inPeriod(p.start))
            .toList();
        final posted = trips.where((p) => p.posted).length;
        final b = _buckets(days);
        final busiest = b.all.isEmpty
            ? -1
            : b.all.indexOf(b.all.reduce((a, c) => a > c ? a : c));
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              CollapsingTitle(
                title: 'Insights',
                subtitle: 'Your travels, in numbers you made',
                actions: [
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: const Icon(Icons.more_horiz_rounded),
                    onSelected: (_) => _explain(context),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'how',
                        child: Text('How these are counted'),
                      ),
                    ],
                  ),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  AppSpace.s,
                  AppSpace.screen,
                  AppSpace.section,
                ),
                sliver: SliverList.list(
                  children: [
                    SegmentedControl(
                      options: _periods,
                      selected: _period,
                      onChanged: (i) => setState(() => _period = i),
                    ),
                    const SizedBox(height: AppSpace.l),
                    AnimatedSwitcher(
                      duration: AppMotion.enter,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, 0.03),
                            end: Offset.zero,
                          ).animate(a),
                          child: child,
                        ),
                      ),
                      child: days.isEmpty
                          ? EmptyState(
                              key: ValueKey('empty-$_period'),
                              art: LineArt.route,
                              title:
                                  'No travel days ${_periods[_period].toLowerCase()}',
                              body: 'Plan a trip, and its days will show up here once you\'ve been.',
                              actionLabel: 'Plan a trip',
                              onAction: () => showNewPlan(context),
                            )
                          : Column(
                              key: ValueKey('data-$_period'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: AppCard(
                                          color: AppColors.surface2,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Days written up',
                                                style: OdysseyType.sans(
                                                  13,
                                                  weight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(
                                                height: AppSpace.s,
                                              ),
                                              StatNumber(
                                                '$pct',
                                                unit: '%',
                                                size: 44,
                                              ),
                                              const SizedBox(
                                                height: AppSpace.m,
                                              ),
                                              ProgressDots(
                                                done: written,
                                                total: days.length,
                                              ),
                                              const SizedBox(
                                                height: AppSpace.s,
                                              ),
                                              Text(
                                                '$written of ${days.length} days',
                                                style: OdysseyType.sans(
                                                  13,
                                                  color: AppColors.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpace.m),
                                      Expanded(
                                        child: AppCard(
                                          color: AppColors.inkCard,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Trips posted',
                                                style: OdysseyType.sans(
                                                  13,
                                                  color: AppColors.onInkCard,
                                                  weight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(
                                                height: AppSpace.m,
                                              ),
                                              Center(
                                                child: RingChart(
                                                  value: trips.isEmpty
                                                      ? 0
                                                      : posted / trips.length,
                                                  size: 104,
                                                  center: Semantics(
                                                    label:
                                                        '$posted of ${trips.length} trips posted',
                                                    excludeSemantics: true,
                                                    child: Text.rich(
                                                      TextSpan(
                                                        text: '$posted',
                                                        style:
                                                            OdysseyType.display(
                                                              32,
                                                              color: AppColors
                                                                  .onInkCard,
                                                              weight: FontWeight
                                                                  .w700,
                                                            ),
                                                        children: [
                                                          TextSpan(
                                                            text:
                                                                '/${trips.length}',
                                                            style:
                                                                OdysseyType.display(
                                                                  20,
                                                                  color: AppColors
                                                                      .inkMuted,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpace.m),
                                AppCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Travel days',
                                        style: OdysseyType.display(
                                          20,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpace.xs),
                                      Text(
                                        'Drag across the bars to see each one.',
                                        style: OdysseyType.sans(
                                          13,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpace.m),
                                      const _Legend(),
                                      const SizedBox(height: AppSpace.l),
                                      BarChart(
                                        key: ValueKey('chart-$_period'),
                                        values: b.all,
                                        secondary: b.written,
                                        labels: b.labels,
                                        format: (i) =>
                                            '${b.all[i].toInt()} days · ${b.written[i].toInt()} written',
                                        summary:
                                            '${days.length} travel days ${_periods[_period].toLowerCase()}, '
                                            '$written written up. Busiest: ${busiest < 0 ? 'none' : b.labels[busiest]} '
                                            'with ${busiest < 0 ? 0 : b.all[busiest].toInt()} days.',
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _explain(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            0,
            AppSpace.screen,
            AppSpace.screen,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How these are counted',
                style: OdysseyType.display(24, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpace.m),
              for (final line in const [
                'A travel day is a day of one of your plans that has already come.',
                'A day is written up once it has a note or a photo.',
                'Trips posted counts plans you\'ve come back from, and how many of those you\'ve posted.',
                'Only your own plans count. Nobody else sees these numbers.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.foreground,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.m),
                      Expanded(
                        child: Text(
                          line,
                          style: OdysseyType.sans(
                            15,
                            color: AppColors.body,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the bars mean, by shape and label, not colour alone.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget key(Color fill, Color? border, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: border == null ? null : Border.all(color: border),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: OdysseyType.sans(13, weight: FontWeight.w500)),
      ],
    );
    return Wrap(
      spacing: AppSpace.l,
      runSpacing: AppSpace.s,
      children: [
        key(AppColors.surface2, AppColors.input, 'Travel days (full bar)'),
        key(AppColors.foreground, null, 'Written up (inner bar)'),
      ],
    );
  }
}
