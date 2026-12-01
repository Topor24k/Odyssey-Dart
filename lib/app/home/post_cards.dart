import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/categories.dart';
import '../../widgets/kit.dart';
import '../../widgets/photo.dart';
import '../routes.dart';
import '../shared/interactions.dart';
import '../shared/safety.dart';

/// A feed post: a story or a travelled plan.
class PostCard extends StatelessWidget {
  const PostCard(this.post, {super.key});

  final Shareable post;

  @override
  Widget build(BuildContext context) => switch (post) {
    Story s => StoryCard(s),
    TripPlan p => PlanCard(p),
    _ => const SizedBox.shrink(),
  };
}

/// Who posted it and when, at the top of a card.
class _Byline extends StatelessWidget {
  const _Byline({
    required this.post,
    required this.ids,
    required this.when,
    required this.kind,
  });

  final Shareable post;
  final List<String> ids;
  final DateTime when;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final people = [for (final id in ids) store.person(id)];
    final first = people.first;
    final names = people
        .map((p) => p.id == 'me' ? 'You' : p.firstName)
        .join(' & ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 10),
      child: Row(
        children: [
          Semantics(
            button: first.id != 'me',
            label: first.id == 'me' ? null : 'Open ${first.name}\'s profile',
            child: GestureDetector(
              onTap: first.id == 'me'
                  ? null
                  : () => openProfile(context, first),
              child: AvatarStack(people, size: 36),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  names,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(
                    14.5,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$kind · ${agoLabel(when)}',
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (post.authorId != 'me')
            IconButton(
              onPressed: () => showPostMenu(context, post),
              tooltip: 'More: report or block',
              icon: Icon(Icons.more_horiz_rounded, color: AppColors.muted),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
        ],
      ),
    );
  }
}

/// A story on the feed: its cover, title and subtitle, where it happened.
/// The whole card opens the article.
class StoryCard extends StatelessWidget {
  const StoryCard(this.story, {super.key});

  final Story story;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => openStory(context, story.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Byline(
            post: story,
            ids: story.writerIds,
            when: story.postedAt,
            kind: story.collaboratorIds.isEmpty
                ? 'Story'
                : 'Story, written together',
          ),
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Hero(
              tag: 'story-${story.id}',
              child: PhotoImage(story.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: AppColors.sageInk,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        story.place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OdysseyType.sans(
                          13,
                          color: AppColors.sageInk,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${story.readMinutes} min read',
                      style: OdysseyType.sans(13, color: AppColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  story.title,
                  style: OdysseyType.display(
                    24,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  story.subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(
                    14.5,
                    color: AppColors.body,
                    height: 1.45,
                  ),
                ),
                if (story.categories.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  CategoryTags(story.categories, compact: true),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
            child: PostActions(post: story),
          ),
        ],
      ),
    );
  }
}

/// A travelled plan on the feed: the route day by day, so you can see at a
/// glance whether it's a trip for you — and copy it if it is.
class PlanCard extends StatelessWidget {
  const PlanCard(this.plan, {super.key});

  final TripPlan plan;

  @override
  Widget build(BuildContext context) {
    final days = plan.days;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => openPlan(context, plan.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Byline(
            post: plan,
            ids: [plan.authorId, ...plan.companionIds],
            when: plan.postedAt,
            kind: 'Travel plan',
          ),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(tag: 'plan-${plan.id}', child: PhotoImage(plan.cover)),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: StatusPill(
                    '${days.length} days · ${plan.stops.length} stops',
                    icon: Icons.route_outlined,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.title,
                  style: OdysseyType.display(
                    24,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                    height: 1.12,
                  ),
                ),
                if (plan.summary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    plan.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OdysseyType.sans(
                      14.5,
                      color: AppColors.body,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                for (var i = 0; i < days.length && i < 3; i++)
                  _RouteLine(
                    day: i + 1,
                    stops: [for (final s in days[i].stops) s.name],
                    last: i == days.length - 1 || i == 2,
                  ),
                if (days.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(left: 30, top: 2),
                    child: Text(
                      '+ ${days.length - 3} more '
                      '${days.length - 3 == 1 ? 'day' : 'days'}',
                      style: OdysseyType.sans(13, color: AppColors.muted),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: PostActions(post: plan),
          ),
        ],
      ),
    );
  }
}

class _RouteLine extends StatelessWidget {
  const _RouteLine({
    required this.day,
    required this.stops,
    required this.last,
  });

  final int day;
  final List<String> stops;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.inkCard,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$day',
                    style: OdysseyType.sans(
                      12,
                      color: Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!last)
                  Expanded(child: Container(width: 1.5, color: AppColors.line)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 10),
              child: Text(
                stops.isEmpty ? 'Free day' : stops.join('  →  '),
                style: OdysseyType.sans(14, color: AppColors.ink, height: 1.35),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
