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
import 'story_editor.dart';

/// Your travel writing: published stories, drafts, and stories written
/// with friends. A new story starts with a pin on the map.
class StoriesScreen extends StatefulWidget {
  const StoriesScreen({super.key});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> {
  final _store = AppStore.instance;
  int _filter = 0;

  bool _passes(Story s) => switch (_filter) {
    1 => s.published,
    2 => !s.published,
    3 => s.collaboratorIds.isNotEmpty || s.authorId != 'me',
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final all = _store.myStories;
        final stories = all.where(_passes).toList();
        final drafts = all.where((s) => !s.published).length;
        return Scaffold(
          bottomNavigationBar: BottomAction(
            child: AppButton(
              label: 'Write a story',
              icon: Icons.edit_outlined,
              onPressed: () => startStory(context),
            ),
          ),
          body: CustomScrollView(
            slivers: [
              const CollapsingTitle(
                title: 'Stories',
                subtitle: 'Written like articles, pinned where they happened',
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Segmented(
                          options: [
                            'All',
                            'Published',
                            drafts == 0 ? 'Drafts' : 'Drafts · $drafts',
                            'With friends',
                          ],
                          selected: _filter,
                          onChanged: (i) => setState(() => _filter = i),
                        ),
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                ),
              ),
              if (stories.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                    child: Text(
                      switch (_filter) {
                        2 =>
                          'No drafts. Everything you\'ve written is out in '
                              'the world.',
                        3 =>
                          'Nothing written with friends yet. Add a friend '
                              'as a co-writer when you write.',
                        _ =>
                          'Your first story starts with a pin. Tap "Write a '
                              'story".',
                      },
                      textAlign: TextAlign.center,
                      style: OdysseyType.sans(
                        15,
                        color: AppColors.muted,
                        height: 1.45,
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList.separated(
                    itemCount: stories.length,
                    itemBuilder: (context, i) => Reveal(
                      key: ValueKey('${stories[i].id}-$_filter'),
                      index: i,
                      child: _StoryRow(story: stories[i]),
                    ),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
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

class _StoryRow extends StatelessWidget {
  const _StoryRow({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final others = story.writerIds
        .where((id) => id != 'me')
        .map(store.person)
        .toList();
    final status = story.published
        ? 'Published ${agoPhrase(story.postedAt)}'
        : 'Draft — only you can see it';
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => story.published
          ? openStory(context, story.id)
          : editStory(context, story),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 120,
            child: PhotoImage(story.cover, width: 96),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        story.published ? Icons.public : Icons.lock_outline,
                        size: 15,
                        color: story.published
                            ? AppColors.sageInk
                            : AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OdysseyType.sans(
                            12.5,
                            color: story.published
                                ? AppColors.sageInk
                                : AppColors.muted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    story.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OdysseyType.display(
                      20,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    story.place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OdysseyType.sans(13, color: AppColors.muted),
                  ),
                  if (others.isNotEmpty)
                    Text(
                      'With ${others.map((p) => p.firstName).join(', ')}',
                      style: OdysseyType.sans(13, color: AppColors.body),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(
              story.published ? Icons.chevron_right : Icons.edit_outlined,
              color: AppColors.muted,
              semanticLabel: story.published ? 'Read' : 'Continue writing',
            ),
          ),
        ],
      ),
    );
  }
}
