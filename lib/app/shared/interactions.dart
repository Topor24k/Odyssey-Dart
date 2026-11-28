import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/motion.dart';
import '../routes.dart';

void toast(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

/// The row under every post: react, comment, save, copy (plans) and share.
/// Each control is a full touch target with a visible count or a tooltip.
class PostActions extends StatelessWidget {
  const PostActions({super.key, required this.post, this.compact = false});

  final Shareable post;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final mine = store.reactionOf(post.id);
        final reactions = store.totalReactions(post.id);
        final comments = store.comments(post.id).length;
        final saved = store.isSaved(post.id);
        final copyable = post is TripPlan && post.authorId != 'me';
        return Row(
          children: [
            _CountButton(
              icon: mine?.icon ?? Icons.favorite_border_rounded,
              color: AppColors.body,
              label: mine?.label ?? 'React',
              count: reactions,
              semantics: mine == null
                  ? 'React, $reactions reactions'
                  : 'You reacted ${mine.label}. $reactions reactions',
              popKey: mine,
              onTap: () => showReactions(context, post.id),
            ),
            _CountButton(
              icon: Icons.chat_bubble_outline_rounded,
              color: AppColors.body,
              label: 'Comment',
              count: comments,
              semantics: '$comments comments',
              onTap: () => showComments(context, post.id),
            ),
            const Spacer(),
            if (copyable)
              _IconAction(
                icon: Icons.content_copy_rounded,
                tooltip: 'Copy plan to my plans',
                onTap: () => copyPlanToMine(context, post.id),
              ),
            Pop(
              trigger: saved,
              child: _IconAction(
                icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border,
                tooltip: saved ? 'Saved — tap to remove' : 'Save',
                selected: saved,
                onTap: () {
                  HapticFeedback.selectionClick();
                  store.toggleSave(post.id);
                  toast(
                    context,
                    store.isSaved(post.id)
                        ? 'Saved. Find it under Saved on Home.'
                        : 'Removed from Saved.',
                  );
                },
              ),
            ),
            _IconAction(
              icon: Icons.ios_share_rounded,
              tooltip: 'Share',
              onTap: () => sharePost(context, post),
            ),
          ],
        );
      },
    );
  }
}

class _CountButton extends StatelessWidget {
  const _CountButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.count,
    required this.semantics,
    required this.onTap,
    this.popKey,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int count;
  final String semantics;
  final VoidCallback onTap;
  final Object? popKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: AnimatedContainer(
            duration: AppMotion.enter,
            curve: AppMotion.ease,
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: ShapeDecoration(
              color: popKey != null ? AppColors.accent : Colors.transparent,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Pop(
                  trigger: popKey,
                  child: Icon(
                    icon,
                    size: 22,
                    color: popKey != null ? AppColors.onAccent : color,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  count == 0 ? label : '$count',
                  style: OdysseyType.sans(
                    13.5,
                    color: popKey != null ? AppColors.onAccent : AppColors.body,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      isSelected: selected,
      icon: Icon(icon, size: 22),
      color: selected ? AppColors.ink : AppColors.body,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    );
  }
}

/// Four labelled reactions to choose from; choosing yours again removes it.
Future<void> showReactions(BuildContext context, String postId) {
  final store = AppStore.instance;
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final mine = store.reactionOf(postId);
        final counts = store.reactionCounts(postId);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'React',
                  style: OdysseyType.display(
                    26,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  mine == null
                      ? 'Let the writer know how it landed.'
                      : 'Tap ${mine.label} again to remove it.',
                  style: OdysseyType.sans(14, color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final r in Reaction.values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _ReactionChoice(
                            reaction: r,
                            count: counts[r] ?? 0,
                            selected: r == mine,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              store.react(postId, r == mine ? null : r);
                              Navigator.of(sheet).pop();
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _ReactionChoice extends StatelessWidget {
  const _ReactionChoice({
    required this.reaction,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final Reaction reaction;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${reaction.label}, $count',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.inkCard : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? AppColors.ink : AppColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Icon(
                  reaction.icon,
                  size: 26,
                  color: selected ? Colors.white : AppColors.ink,
                ),
                const SizedBox(height: 6),
                Text(
                  reaction.label,
                  textAlign: TextAlign.center,
                  style: OdysseyType.sans(
                    12,
                    color: selected ? Colors.white : AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$count',
                  style: OdysseyType.sans(
                    12,
                    color: selected ? Colors.white70 : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The comments on a post, with a box to add yours.
Future<void> showComments(BuildContext context, String postId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CommentsSheet(postId: postId),
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.postId});

  final String postId;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _text = TextEditingController();
  final _store = AppStore.instance;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    _store.addComment(widget.postId, text);
    _text.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: ListenableBuilder(
            listenable: _store,
            builder: (context, _) {
              final comments = _store.comments(widget.postId);
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      comments.isEmpty
                          ? 'Comments'
                          : 'Comments · ${comments.length}',
                      style: OdysseyType.display(
                        26,
                        color: AppColors.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Flexible(
                    child: comments.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                            child: Text(
                              'No comments yet. Be the first to say something '
                              'kind or ask a question.',
                              style: OdysseyType.sans(
                                14,
                                color: AppColors.muted,
                                height: 1.45,
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                            itemCount: comments.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, i) {
                              final c = comments[i];
                              final who = _store.person(c.authorId);
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Avatar(who, size: 36),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${c.authorId == 'me' ? 'You' : who.name} · '
                                          '${agoLabel(c.at)}',
                                          style: OdysseyType.sans(
                                            12.5,
                                            color: AppColors.muted,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          c.text,
                                          style: OdysseyType.sans(
                                            15,
                                            color: AppColors.ink,
                                            height: 1.45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            minLines: 1,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _send(),
                            style: OdysseyType.sans(15, color: AppColors.ink),
                            decoration: InputDecoration(
                              hintText: 'Add a comment',
                              hintStyle: OdysseyType.sans(
                                15,
                                color: AppColors.muted,
                              ),
                              filled: true,
                              fillColor: AppColors.card,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: AppColors.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: AppColors.line),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _text.text.trim().isEmpty ? null : _send,
                          tooltip: 'Send comment',
                          icon: const Icon(Icons.send_rounded),
                          color: AppColors.ink,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Copies someone's plan into yours, with a way straight to it.
void copyPlanToMine(BuildContext context, String planId) {
  HapticFeedback.mediumImpact();
  final copy = AppStore.instance.copyPlan(planId);
  toast(
    context,
    'Copied to your Plans, starting ${dayLabel(copy.start)}. Change '
    'anything you like.',
    action: SnackBarAction(
      label: 'Open',
      textColor: AppColors.accent,
      onPressed: () => openPlan(context, copy.id),
    ),
  );
}

/// Opens the phone's share sheet; falls back to copying the text.
Future<void> sharePost(BuildContext context, Shareable post) async {
  final text = switch (post) {
    Story s => '“${s.title}” — a story from ${s.place}, on Odyssey.',
    TripPlan p =>
      '${p.title}: a ${p.days.length}-day plan with '
          '${p.stops.length} stops, on Odyssey.',
    _ => 'Something worth reading on Odyssey.',
  };
  try {
    await SharePlus.instance.share(ShareParams(text: text));
  } on Exception {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, 'Copied to share.');
  }
}

/// Choose friends — to write a story with, or to bring on a plan.
Future<List<String>?> pickFriends(
  BuildContext context, {
  required String title,
  required List<String> selected,
}) {
  final store = AppStore.instance;
  final chosen = {...selected};
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (context, setSheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: OdysseyType.display(
                  26,
                  color: AppColors.ink,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Only friends can be added. Find more in Community.',
                style: OdysseyType.sans(14, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              for (final p in store.friends)
                CheckboxListTile(
                  value: chosen.contains(p.id),
                  onChanged: (v) => setSheet(
                    () => v! ? chosen.add(p.id) : chosen.remove(p.id),
                  ),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.trailing,
                  activeColor: AppColors.accent,
                  secondary: Avatar(p, size: 40),
                  title: Text(
                    p.name,
                    style: OdysseyType.sans(
                      15,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    p.style,
                    style: OdysseyType.sans(13, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.inkCard,
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.of(sheet).pop(chosen.toList()),
                child: Text(
                  chosen.isEmpty ? 'Done' : 'Done · ${chosen.length} chosen',
                  style: OdysseyType.sans(
                    15,
                    color: Colors.white,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Asks before something can't be undone. True if confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool destructive = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.canvas,
      title: Text(
        title,
        style: OdysseyType.display(
          24,
          color: AppColors.ink,
          weight: FontWeight.w600,
        ),
      ),
      content: Text(
        body,
        style: OdysseyType.sans(15, color: AppColors.body, height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(
            'Cancel',
            style: OdysseyType.sans(15, color: AppColors.ink),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(
            action,
            style: OdysseyType.sans(
              15,
              color: destructive ? AppColors.alert : AppColors.ink,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
