import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/motion.dart';
import '../../widgets/photo.dart';
import '../../widgets/ui.dart';
import '../app_shell.dart';
import '../routes.dart';
import 'plan_sheets.dart';

/// Your trip plans, grouped by where each one stands.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final today = store.today;
        final plans = store.myPlans;
        final groups = [
          for (final stage in const [
            PlanStage.travelling,
            PlanStage.travelled,
            PlanStage.upcoming,
            PlanStage.posted,
          ])
            (stage, plans.where((p) => p.stage(today) == stage).toList()),
        ].where((g) => g.$2.isNotEmpty).toList();
        return Scaffold(
          bottomNavigationBar: BottomAction(
            child: AppButton(
              label: 'Plan a trip',
              icon: Icons.add_rounded,
              onPressed: () => showNewPlan(context),
            ),
          ),
          body: CustomScrollView(
            slivers: [
              const CollapsingTitle(
                title: 'Plans',
                subtitle: 'Trips planned day by day, stop by stop',
              ),
              if (groups.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 40, 24, 0),
                    child: Text(
                      'No plans yet. Start one, or copy a plan you like from '
                      'Home.',
                      textAlign: TextAlign.center,
                      style: OdysseyType.sans(
                        15,
                        color: AppColors.muted,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
              for (final (stage, list) in groups) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                    child: SectionHeader(switch (stage) {
                      PlanStage.travelling => 'Travelling now',
                      PlanStage.travelled => 'Back home — ready to post',
                      PlanStage.upcoming => 'Coming up',
                      PlanStage.posted => 'Posted',
                    }, trailingText: '${list.length}'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    itemBuilder: (context, i) => Reveal(
                      index: i,
                      child: _PlanRow(plan: list[i]),
                    ),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                  ),
                ),
              ],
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

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context) {
    final today = AppStore.instance.today;
    final stage = plan.stage(today);
    final written = plan.days.where((d) => d.documented).length;
    final detail = switch (stage) {
      PlanStage.upcoming => 'Starts ${relativeDay(plan.start).toLowerCase()}',
      PlanStage.travelling =>
        'Day ${today.difference(plan.dateOf(0)).inDays + 1} of ${plan.days.length} today',
      PlanStage.travelled => '$written of ${plan.days.length} days written up',
      PlanStage.posted => 'Posted ${agoPhrase(plan.postedAt)}',
    };
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => openPlan(context, plan.id),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 112,
            child: PhotoImage(plan.cover, width: 96),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plan.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OdysseyType.display(
                      21,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${dayLabel(plan.start)} – ${dayLabel(plan.end)}',
                    style: OdysseyType.sans(13, color: AppColors.body),
                  ),
                  Text(
                    '${plan.days.length} days · ${plan.stops.length} stops',
                    style: OdysseyType.sans(13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    style: OdysseyType.sans(
                      13,
                      color: AppColors.sageInk,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(Icons.chevron_right, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
