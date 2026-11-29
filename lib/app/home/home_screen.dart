import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';
import '../app_shell.dart';
import '../community/reminder_settings.dart';
import '../plans/plan_sheets.dart';
import '../routes.dart';
import '../stories/story_editor.dart';
import 'post_cards.dart';

/// Home: the trip that matters right now, quick ways in, your friends,
/// what's coming up, then everything the circle has posted.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = AppStore.instance;
  int _feed = 0;

  List<Shareable> _posts() {
    final all = _store.feed;
    return switch (_feed) {
      1 => all.where((p) {
        final ids = switch (p) {
          Story s => s.writerIds,
          TripPlan t => [t.authorId, ...t.companionIds],
          _ => [p.authorId],
        };
        return ids.any(_store.isFriend);
      }).toList(),
      2 => all.where((p) => _store.isSaved(p.id)).toList(),
      _ => all,
    };
  }

  Future<void> _refresh() => _store.load();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final posts = _posts();
        // The first load shows the layout's skeleton; refreshes keep what's
        // on screen while the pull spinner turns.
        final loading = _store.loading && !_store.loaded;
        return RefreshIndicator(
          onRefresh: _refresh,
          color: AppColors.onAccent,
          backgroundColor: AppColors.accent,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.screen,
                      AppSpace.m,
                      AppSpace.m,
                      0,
                    ),
                    child: _Header(store: _store),
                  ),
                ),
              ),
              if (loading)
                const SliverToBoxAdapter(child: _Skeleton())
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    AppSpace.l,
                    AppSpace.screen,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Reveal(
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Expanded(flex: 3, child: _TripHero()),
                                const SizedBox(width: AppSpace.l),
                                Expanded(
                                  flex: 2,
                                  child: _ComingUp(store: _store),
                                ),
                              ],
                            )
                          : const _TripHero(),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Reveal(
                    index: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.section - 8),
                      child: _QuickActions(),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Reveal(
                    index: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.section - 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.screen,
                            ),
                            child: SectionHeader(
                              'Friends',
                              onAction: () => openCommunity(context),
                            ),
                          ),
                          const SizedBox(height: AppSpace.s),
                          if (_store.friends.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.screen,
                              ),
                              child: ListRow(
                                icon: Icons.person_add_alt_1_outlined,
                                title: _store.friendRequests.isEmpty
                                    ? 'Find travellers to follow'
                                    : '${_store.friendRequests.length} friend '
                                          '${_store.friendRequests.length == 1 ? 'request' : 'requests'}',
                                subtitle: _store.friendRequests.isEmpty
                                    ? 'Their stories and plans show up here.'
                                    : 'Tap to see who wants to connect.',
                                highlight: _store.friendRequests.isNotEmpty,
                                onTap: () => openCommunity(context),
                              ),
                            )
                          else
                            AvatarRow(
                              people: _store.friends,
                              onTap: (p) => openProfile(context, p),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!wide)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.screen,
                      AppSpace.l,
                      AppSpace.screen,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Reveal(index: 3, child: _ComingUp(store: _store)),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    AppSpace.section,
                    AppSpace.screen,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          'From the circle',
                          trailingText: posts.isEmpty
                              ? null
                              : '${posts.length} posts',
                        ),
                        const SizedBox(height: AppSpace.m),
                        Segmented(
                          options: const ['For you', 'Friends', 'Saved'],
                          selected: _feed,
                          onChanged: (i) => setState(() => _feed = i),
                        ),
                        const SizedBox(height: AppSpace.l),
                      ],
                    ),
                  ),
                ),
                if (posts.isEmpty)
                  SliverToBoxAdapter(
                    child: _feed == 2
                        ? const EmptyState(
                            art: LineArt.bookmark,
                            title: 'Nothing saved yet',
                            body: 'Tap the bookmark on any story or plan to keep it here.',
                          )
                        : _feed == 1
                        ? EmptyState(
                            art: LineArt.search,
                            title: 'Nothing from friends yet',
                            body: 'Add a few travellers and their posts will show up here.',
                            actionLabel: 'Find friends',
                            onAction: () => openCommunity(context),
                          )
                        : EmptyState(
                            art: LineArt.book,
                            title: 'The feed is quiet',
                            body: 'Write the first story, or find travellers to follow.',
                            actionLabel: 'Write a story',
                            onAction: () => startStory(context),
                          ),
                  )
                else if (wide)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.screen,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var col = 0; col < 2; col++) ...[
                            if (col == 1) const SizedBox(width: AppSpace.l),
                            Expanded(
                              child: Column(
                                children: [
                                  for (var i = col; i < posts.length; i += 2)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: AppSpace.l,
                                      ),
                                      child: PostCard(posts[i]),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.screen,
                    ),
                    sliver: SliverList.separated(
                      itemCount: posts.length,
                      itemBuilder: (context, i) => Reveal(
                        key: ValueKey('${posts[i].id}-$_feed'),
                        index: math.min(i, 4),
                        child: PostCard(posts[i]),
                      ),
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpace.l),
                    ),
                  ),
                if (posts.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.l),
                      child: Text(
                        'You\'re all caught up.',
                        textAlign: TextAlign.center,
                        style: OdysseyType.sans(13, color: AppColors.muted),
                      ),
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

/// Avatar, greeting and the reminders bell.
class _Header extends StatelessWidget {
  const _Header({required this.store});

  final AppStore store;

  String get _part {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning'
        : (h < 18 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final nudges = store.nudges;
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Your profile',
          excludeSemantics: true,
          child: Press(
            child: GestureDetector(
              onTap: () => openProfile(context, store.me),
              child: Avatar(store.me, size: 48),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_part, style: OdysseyType.sans(13, color: AppColors.muted)),
              Text(
                store.me.firstName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OdysseyType.display(24, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
        _Bell(count: nudges.length, onTap: () => _showReminders(context)),
      ],
    );
  }

  void _showReminders(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _RemindersSheet(),
    );
  }
}

/// The bell rings once when there's something new.
class _Bell extends StatefulWidget {
  const _Bell({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> with SingleTickerProviderStateMixin {
  late final _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
    if (widget.count > 0) {
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && !AppMotion.reduced(context)) _ring.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: widget.count == 0
          ? 'Reminders, none'
          : 'Reminders, ${widget.count} waiting',
      button: true,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _ring,
        builder: (context, child) => Transform.rotate(
          angle: math.sin(_ring.value * math.pi * 6) * 0.25 * (1 - _ring.value),
          alignment: Alignment.topCenter,
          child: child,
        ),
        child: RoundIconButton(
          icon: Icons.notifications_none_rounded,
          tooltip: 'Reminders',
          badge: widget.count > 0,
          onTap: widget.onTap,
        ),
      ),
    );
  }
}

class _RemindersSheet extends StatelessWidget {
  const _RemindersSheet();

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final nudges = store.nudges;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.75,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                0,
                AppSpace.screen,
                AppSpace.screen,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Reminders',
                        style: OdysseyType.display(24, weight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () => showReminderSettings(context),
                      child: Text(
                        'Settings',
                        style: OdysseyType.sans(15, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s),
                if (nudges.isEmpty)
                  const EmptyState(
                    art: LineArt.check,
                    title: 'All done',
                    body: 'Nothing to write up or post right now.',
                  ),
                for (final n in nudges)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.m),
                    child: SwipeRow(
                      key: ValueKey(n.id),
                      actions: [
                        SwipeAction(
                          label: 'Dismiss',
                          icon: Icons.close_rounded,
                          onTap: () => store.dismissNudge(n.id),
                        ),
                      ],
                      child: AppCard(
                        color: AppColors.surface,
                        padding: const EdgeInsets.all(AppSpace.l),
                        onTap: () {
                          Navigator.of(context).pop();
                          _act(context, n);
                        },
                        child: Row(
                          children: [
                            IconTile(switch (n.kind) {
                              NudgeKind.documentDay => Icons.edit_note_rounded,
                              NudgeKind.postPlan => Icons.flight_land_rounded,
                              NudgeKind.finishDraft => Icons.drafts_outlined,
                            }, size: 48),
                            const SizedBox(width: AppSpace.m),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.title,
                                    style: OdysseyType.sans(
                                      15,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    n.body,
                                    style: OdysseyType.sans(
                                      13,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpace.s),
                            Text(
                              n.action,
                              style: OdysseyType.sans(
                                13,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (nudges.isNotEmpty)
                  Text(
                    'Swipe a reminder left to dismiss it.',
                    textAlign: TextAlign.center,
                    style: OdysseyType.sans(13, color: AppColors.muted),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _act(BuildContext context, Nudge n) {
    final store = AppStore.instance;
    switch (n.kind) {
      case NudgeKind.documentDay:
        documentPlanDay(context, n.planId!, n.dayIndex!);
      case NudgeKind.postPlan:
        openPlan(context, n.planId!);
      case NudgeKind.finishDraft:
        final story = store.story(n.storyId!);
        if (story != null) editStory(context, story);
    }
  }
}

/// The ink hero: your trip right now, or the next one, as one big number.
class _TripHero extends StatelessWidget {
  const _TripHero();

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final today = store.today;
    final active = store.myPlans
        .where((p) => p.stage(today) == PlanStage.travelling)
        .firstOrNull;
    final next = store.myPlans
        .where((p) => p.stage(today) == PlanStage.upcoming)
        .firstOrNull;
    final plan = active ?? next;
    final onInk = AppColors.onInkCard;
    final muted = AppColors.inkMuted;
    if (plan == null) {
      return InkHeroCard(
        tabLabel: 'Write a story',
        onTab: () => startStory(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No trip planned',
              style: OdysseyType.sans(
                13,
                color: muted,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpace.s),
            Text(
              'Write about a trip you\'ve taken, or plan the next one.',
              style: OdysseyType.display(
                24,
                color: onInk,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }
    final dayIndex = today.difference(plan.dateOf(0)).inDays;
    final daysUntil = plan.dateOf(0).difference(today).inDays;
    final stops = active != null ? plan.days[dayIndex].stops : const <Stop>[];
    return Hero(
      tag: 'plan-hero-${plan.id}',
      child: InkHeroCard(
        semanticLabel: active != null
            ? 'Travelling now, day ${dayIndex + 1} of ${plan.days.length} of ${plan.title}'
            : '${plan.title} starts in $daysUntil days',
        tabLabel: active != null ? 'Write up today' : 'Add a stop',
        onTab: () => active != null
            ? documentPlanDay(context, plan.id, dayIndex)
            : showStopEditor(context, plan, 0),
        onTap: () => openPlan(context, plan.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              active != null ? 'Travelling now' : 'Next trip',
              style: OdysseyType.sans(
                13,
                color: muted,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              plan.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OdysseyType.display(
                20,
                color: onInk,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpace.m),
            active != null
                ? StatNumber(
                    'Day ${dayIndex + 1}',
                    unit: 'of ${plan.days.length}',
                    color: onInk,
                    unitColor: muted,
                  )
                : StatNumber(
                    '$daysUntil',
                    unit: daysUntil == 1 ? 'day to go' : 'days to go',
                    color: onInk,
                    unitColor: muted,
                  ),
            const SizedBox(height: AppSpace.m),
            Text(
              active != null
                  ? (stops.isEmpty
                        ? 'No stops planned today'
                        : 'Today: ${stops.map((s) => s.name).join(' → ')}')
                  : '${dayLabel(plan.start)} – ${dayLabel(plan.end)} · ${plan.stops.length} stops',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: OdysseyType.sans(15, color: onInk.withValues(alpha: 0.86)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Five ways in. The last, More, is lime.
class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen - 6),
      child: Row(
        children: [
          IconCircle(
            icon: Icons.auto_stories_outlined,
            label: 'Stories',
            onTap: () => openStories(context),
          ),
          IconCircle(
            icon: Icons.route_outlined,
            label: 'Plans',
            onTap: () => openPlans(context),
          ),
          IconCircle(
            icon: Icons.calendar_today_outlined,
            label: 'Schedule',
            onTap: () => openSchedule(context),
          ),
          IconCircle(
            icon: Icons.insights_rounded,
            label: 'Insights',
            onTap: () => openInsights(context),
          ),
          IconCircle(
            icon: Icons.more_horiz_rounded,
            label: 'More',
            filled: true,
            onTap: () => _more(context),
          ),
        ],
      ),
    );
  }

  void _more(BuildContext context) {
    final store = AppStore.instance;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) {
        Widget row(
          IconData icon,
          String label,
          String detail,
          VoidCallback onTap,
        ) => ListRow(
          icon: icon,
          title: label,
          subtitle: detail,
          onTap: () {
            Navigator.of(sheet).pop();
            onTap();
          },
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screen,
              0,
              AppSpace.screen,
              AppSpace.l,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'More',
                  style: OdysseyType.display(24, weight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpace.s),
                row(
                  Icons.people_outline_rounded,
                  'Community',
                  'Find friends and travel with them',
                  () => openCommunity(context),
                ),
                row(
                  Icons.person_outline_rounded,
                  'Profile and settings',
                  'Reminders, dark mode, sign out',
                  () => openProfile(context, store.me),
                ),
                row(
                  Icons.notifications_none_rounded,
                  'Reminders',
                  'Choose which nudges you get',
                  () => showReminderSettings(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The next few things on your schedule, with their times.
class _ComingUp extends StatelessWidget {
  const _ComingUp({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final items = store.upcoming.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Coming up', onAction: () => openSchedule(context)),
        const SizedBox(height: AppSpace.s),
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.l,
            vertical: AppSpace.s,
          ),
          child: items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.l),
                  child: Text(
                    'Nothing scheduled. Use the + to add something.',
                    style: OdysseyType.sans(15, color: AppColors.muted),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListRow(
                        icon: Icons.event_outlined,
                        highlight: i == 0,
                        title: items[i].title,
                        subtitle:
                            '${relativeDay(items[i].start)} · ${items[i].place}',
                        value: timeLabel(items[i].start),
                        onTap: () => openSchedule(context),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// The loading skeleton: the same shapes as the page it stands in for.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          AppSpace.l,
          AppSpace.screen,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(height: 60, width: 160, radius: AppRadius.hero),
            const SizedBox(height: 0),
            const SkeletonBox(height: 220, radius: AppRadius.hero),
            const SizedBox(height: AppSpace.section - 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 5; i++)
                  const Column(
                    children: [
                      SkeletonBox(width: 56, height: 56, radius: 28),
                      SizedBox(height: 8),
                      SkeletonBox(width: 44, height: 12),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.section - 8),
            const SkeletonBox(height: 20, width: 120),
            const SizedBox(height: AppSpace.m),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  const SkeletonBox(width: 60, height: 60, radius: 30),
                  const SizedBox(width: AppSpace.l),
                ],
              ],
            ),
            const SizedBox(height: AppSpace.l),
            const SkeletonBox(height: 200, radius: AppRadius.card),
          ],
        ),
      ),
    );
  }
}
