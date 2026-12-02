import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:odyssey_map/odyssey_map.dart' show GetDirectionsButton;

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/categories.dart';
import '../../widgets/kit.dart';
import '../../widgets/photo.dart';
import '../../widgets/photo_tools.dart';
import '../../widgets/rich_text.dart';
import '../routes.dart';
import '../shared/interactions.dart';
import '../shared/safety.dart';
import 'story_editor.dart';

/// A story read in full, like an article: cover, title, who wrote it and
/// where, then the words and photos as they were laid out.
class StoryScreen extends StatelessWidget {
  const StoryScreen({super.key, required this.storyId});

  final String storyId;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final story = store.story(storyId);
        if (story == null) return const Scaffold();
        final mine = story.writerIds.contains('me');
        final width = MediaQuery.sizeOf(context).width;
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                stretch: true,
                expandedHeight: 300,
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
                  if (mine)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: RoundIconButton(
                        icon: Icons.edit_outlined,
                        tooltip: 'Edit story',
                        onTap: () => editStory(context, story),
                      ),
                    ),
                  if (story.authorId == 'me')
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
                      child: RoundIconButton(
                        icon: Icons.delete_outline,
                        tooltip: 'Delete story',
                        onTap: () => _delete(context, story),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
                      child: RoundIconButton(
                        icon: Icons.more_horiz_rounded,
                        tooltip: 'More: report or block',
                        onTap: () => showPostMenu(context, story),
                      ),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: GestureDetector(
                    onTap: () => showPhotoViewer(context, story.photos),
                    child: Hero(
                      tag: 'story-${story.id}',
                      child: PhotoImage(story.cover),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    // A readable line length on wide screens.
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        width > 640 ? 0 : 22,
                        22,
                        width > 640 ? 0 : 22,
                        MediaQuery.paddingOf(context).bottom + 32,
                      ),
                      child: _Article(story: story),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _delete(BuildContext context, Story story) async {
    final ok = await confirmAction(
      context,
      title: 'Delete this story?',
      body: story.published
          ? '“${story.title}” will be removed from Home, the map and your '
                'Stories.'
          : 'This draft will be deleted.',
      action: 'Delete',
    );
    if (!ok || !context.mounted) return;
    final store = AppStore.instance;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    final removed = store.deleteStory(story.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Story deleted.'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.accent,
            onPressed: () {
              if (removed != null) store.saveStory(removed);
            },
          ),
        ),
      );
  }
}

class _Article extends StatelessWidget {
  const _Article({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final writers = [for (final id in story.writerIds) store.person(id)];
    final names = writers.map((p) => p.id == 'me' ? 'You' : p.name).join(' & ');
    final prose = OdysseyType.display(20, color: AppColors.ink, height: 1.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!story.published) ...[
          StatusPill(
            'Draft — only you can see this',
            icon: Icons.lock_outline,
            background: AppColors.tile,
          ),
          const SizedBox(height: 12),
        ],
        Semantics(
          header: true,
          child: Text(
            story.title,
            style: OdysseyType.display(
              34,
              color: AppColors.ink,
              weight: FontWeight.w600,
              height: 1.08,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          story.subtitle,
          style: OdysseyType.display(
            20,
            color: AppColors.body,
            italic: true,
            height: 1.4,
          ),
        ),
        if (story.categories.isNotEmpty) ...[
          const SizedBox(height: 14),
          CategoryTags(story.categories),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            AvatarStack(writers, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    names,
                    style: OdysseyType.sans(
                      15,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${agoLabel(story.postedAt)} · ${story.readMinutes} min read',
                    style: OdysseyType.sans(13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          button: true,
          label: 'Show ${story.place} on the map',
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              store.showOnMap(story.id);
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: AppColors.sageInk,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      story.place,
                      style: OdysseyType.sans(
                        14,
                        color: AppColors.sageInk,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'See on map',
                    style: OdysseyType.sans(
                      14,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: AppColors.ink),
                ],
              ),
            ),
          ),
        ),
        // Directions from where you are to where this happened.
        Align(
          alignment: Alignment.centerLeft,
          child: GetDirectionsButton(story.point, label: story.place),
        ),
        const Divider(height: 28),
        for (final b in story.blocks)
          switch (b) {
            TextBlock t => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              // Full width, so centred, right and justified lines show.
              child: SizedBox(
                width: double.infinity,
                child: EmphasisText(
                  t.text,
                  style: prose,
                  textAlign: textAlignOf(t.align),
                ),
              ),
            ),
            ImageBlock i => Padding(
              padding: const EdgeInsets.only(bottom: 22, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => showPhotoViewer(
                      context,
                      story.photos,
                      initial: story.photos.indexOf(i.photo),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 3 / 2,
                        child: PhotoImage(i.photo),
                      ),
                    ),
                  ),
                  if (i.caption.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      i.caption,
                      style: OdysseyType.sans(13.5, color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
          },
        if (story.published) ...[
          const Divider(height: 24),
          PostActions(post: story),
          const SizedBox(height: 8),
          _CommentPreview(postId: story.id),
        ],
        const SizedBox(height: 24),
        const Center(child: OrnamentRule()),
        if (writers.any((p) => p.id != 'me')) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () =>
                  openProfile(context, writers.firstWhere((p) => p.id != 'me')),
              child: Text(
                'More from ${writers.firstWhere((p) => p.id != 'me').firstName}',
                style: OdysseyType.sans(
                  14,
                  color: AppColors.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CommentPreview extends StatelessWidget {
  const _CommentPreview({required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final comments = store.comments(postId);
    if (comments.isEmpty) return const SizedBox.shrink();
    final last = comments.last;
    final who = store.person(last.authorId);
    return AppCard(
      onTap: () => showComments(context, postId),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(who, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  last.authorId == 'me' ? 'You' : who.name,
                  style: OdysseyType.sans(
                    13,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  last.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(14, color: AppColors.body),
                ),
                const SizedBox(height: 4),
                Text(
                  comments.length == 1
                      ? 'Reply'
                      : 'See all ${comments.length} comments',
                  style: OdysseyType.sans(
                    13,
                    color: AppColors.sageInk,
                    weight: FontWeight.w600,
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
