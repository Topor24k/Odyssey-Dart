import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';
import '../routes.dart';
import 'reaction_popup.dart';
import 'safety.dart';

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
            Builder(
              builder: (anchor) => _CountButton(
                icon: mine?.icon ?? Icons.favorite_border_rounded,
                color: AppColors.body,
                label: mine?.label ?? 'React',
                count: reactions,
                semantics: mine == null
                    ? 'React, $reactions reactions'
                    : 'You reacted ${mine.label}. $reactions reactions',
                popKey: mine,
                onTap: () => showReactions(anchor, post.id),
              ),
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

/// The floating reaction picker for a post, opened from [anchor] — the
/// button that was tapped. Choosing yours again removes it.
Future<void> showReactions(BuildContext anchor, String postId) {
  final store = AppStore.instance;
  return showReactionPopup(
    anchor,
    current: store.reactionOf(postId),
    counts: store.reactionCounts(postId),
    onChanged: (r) => store.react(postId, r),
  );
}

/// The comments on a post, with a box to add yours. Each comment can be
/// reacted to and replied to; replies sit indented under their thread.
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
  final _focus = FocusNode();
  final _store = AppStore.instance;

  /// The comment you're answering, if any.
  Comment? _replyTo;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    _store.addComment(widget.postId, text, replyTo: _replyTo?.id);
    _text.clear();
    setState(() => _replyTo = null);
  }

  void _reply(Comment c) {
    setState(() => _replyTo = c);
    // Answering a reply: name who you're talking to, since the thread
    // belongs to someone else.
    if (c.isReply && c.authorId != 'me' && _text.text.isEmpty) {
      _text.text = '@${_firstName(c.authorId)} ';
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    }
    _focus.requestFocus();
  }

  void _cancelReply() {
    final mention = _replyTo == null
        ? ''
        : '@${_firstName(_replyTo!.authorId)} ';
    if (_text.text == mention) _text.clear();
    setState(() => _replyTo = null);
  }

  String _firstName(String personId) =>
      personId == 'me' ? 'you' : _store.person(personId).name.split(' ').first;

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
              final total = _store.comments(widget.postId).length;
              final threads = _store.threads(widget.postId);
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      total == 0 ? 'Comments' : 'Comments · $total',
                      style: OdysseyType.display(
                        26,
                        color: AppColors.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Flexible(
                    child: threads.isEmpty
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
                        : ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                            children: [
                              for (final c in threads) ...[
                                _CommentTile(
                                  postId: widget.postId,
                                  comment: c,
                                  replying: _replyTo?.id == c.id,
                                  onReply: () => _reply(c),
                                ),
                                for (final r in _store.replies(
                                  widget.postId,
                                  c.id,
                                ))
                                  _CommentTile(
                                    postId: widget.postId,
                                    comment: r,
                                    replying: _replyTo?.id == r.id,
                                    onReply: () => _reply(r),
                                  ),
                              ],
                            ],
                          ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AnimatedSize(
                          duration: AppMotion.enter,
                          curve: AppMotion.ease,
                          alignment: Alignment.topCenter,
                          child: _replyTo == null
                              ? const SizedBox(width: double.infinity)
                              : _ReplyingTo(
                                  name: _replyTo!.authorId == 'me'
                                      ? 'yourself'
                                      : _store.person(_replyTo!.authorId).name,
                                  onCancel: _cancelReply,
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _text,
                                  focusNode: _focus,
                                  minLines: 1,
                                  maxLines: 4,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  onChanged: (_) => setState(() {}),
                                  onSubmitted: (_) => _send(),
                                  style: OdysseyType.sans(
                                    15,
                                    color: AppColors.ink,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: _replyTo == null
                                        ? 'Add a comment'
                                        : 'Write a reply',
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
                                      borderSide: BorderSide(
                                        color: AppColors.line,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(24),
                                      borderSide: BorderSide(
                                        color: AppColors.line,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _text.text.trim().isEmpty
                                    ? null
                                    : _send,
                                tooltip: _replyTo == null
                                    ? 'Send comment'
                                    : 'Send reply',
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

/// One comment: who and when, what they said, then React and Reply.
class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.postId,
    required this.comment,
    required this.onReply,
    this.replying = false,
  });

  final String postId;
  final Comment comment;
  final VoidCallback onReply;

  /// Whether this is the comment being answered right now.
  final bool replying;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final who = store.person(comment.authorId);
    final mine = store.commentReactionOf(comment.id);
    final counts = store.commentReactionCounts(comment.id);
    final total = store.totalCommentReactions(comment.id);
    final reply = comment.isReply;
    return AnimatedContainer(
      duration: AppMotion.enter,
      curve: AppMotion.ease,
      margin: EdgeInsets.only(left: reply ? 46 : 0, top: reply ? 2 : 10),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      decoration: BoxDecoration(
        color: replying ? AppColors.surface2 : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(who, size: reply ? 28 : 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${comment.authorId == 'me' ? 'You' : who.name} · '
                  '${agoLabel(comment.at)}',
                  style: OdysseyType.sans(
                    13,
                    color: AppColors.muted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                _CommentText(comment.text),
                Transform.translate(
                  offset: const Offset(-10, 0),
                  child: Row(
                    children: [
                      Builder(
                        builder: (anchor) => _SmallAction(
                          icon: mine?.icon ?? Icons.favorite_border_rounded,
                          label: mine?.label ?? 'React',
                          active: mine != null,
                          semantics: mine == null
                              ? 'React to ${who.name}\'s comment'
                              : 'You reacted ${mine.label}. Change reaction',
                          onTap: () => showReactionPopup(
                            anchor,
                            current: mine,
                            counts: counts,
                            onChanged: (r) =>
                                store.reactToComment(comment.id, r),
                          ),
                        ),
                      ),
                      _SmallAction(
                        icon: Icons.reply_rounded,
                        label: 'Reply',
                        semantics: comment.authorId == 'me'
                            ? 'Reply to your comment'
                            : 'Reply to ${who.name}',
                        onTap: onReply,
                      ),
                      const Spacer(),
                      if (total > 0)
                        _ReactionTally(counts: counts, total: total),
                      if (comment.authorId == 'me')
                        IconButton(
                          tooltip: 'Delete your comment',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          onPressed: () async {
                            final ok = await confirmAction(
                              context,
                              title: 'Delete your comment?',
                              body: comment.isReply
                                  ? 'It will be gone for everyone.'
                                  : 'It will be gone for everyone, with the '
                                        'replies under it.',
                              action: 'Delete',
                            );
                            if (ok) store.deleteComment(postId, comment.id);
                          },
                        )
                      else
                        IconButton(
                          tooltip: 'More: report or block',
                          icon: Icon(
                            Icons.more_horiz_rounded,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            builder: (sheet) => SafeArea(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  16,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListRow(
                                      icon: Icons.flag_outlined,
                                      title: 'Report comment',
                                      subtitle:
                                          'Tell us if it breaks the rules',
                                      onTap: () {
                                        Navigator.of(sheet).pop();
                                        showReportSheet(
                                          context,
                                          target: ReportTarget.comment,
                                          id: comment.id,
                                          about: who,
                                        );
                                      },
                                    ),
                                    ListRow(
                                      icon: Icons.block_rounded,
                                      title: 'Block ${who.firstName}',
                                      subtitle: 'Hide everything from them',
                                      onTap: () {
                                        Navigator.of(sheet).pop();
                                        confirmBlock(context, who);
                                      },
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Comment text, with a leading @mention picked out.
class _CommentText extends StatelessWidget {
  const _CommentText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = OdysseyType.sans(15, color: AppColors.ink, height: 1.45);
    final mention = RegExp(r'^@\S+').firstMatch(text);
    if (mention == null) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(
            text: mention.group(0),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: text.substring(mention.end)),
        ],
      ),
    );
  }
}

/// React and Reply under a comment: small, but a full 44px tall to tap.
class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.icon,
    required this.label,
    required this.semantics,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final String semantics;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.onAccent : AppColors.body;
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: AppMotion.enter,
              curve: AppMotion.ease,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: ShapeDecoration(
                color: active ? AppColors.accent : Colors.transparent,
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Pop(
                    trigger: active ? label : null,
                    child: Icon(icon, size: 16, color: color),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: OdysseyType.sans(
                      13,
                      color: color,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The two most-used reactions on a comment, and how many in all.
class _ReactionTally extends StatelessWidget {
  const _ReactionTally({required this.counts, required this.total});

  final Map<Reaction, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final top =
        (counts.entries.where((e) => e.value > 0).toList()
              ..sort((a, b) => b.value.compareTo(a.value)))
            .take(2)
            .map((e) => e.key);
    return Semantics(
      label: '$total ${total == 1 ? 'reaction' : 'reactions'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in top)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(r.icon, size: 14, color: AppColors.muted),
            ),
          const SizedBox(width: 2),
          Text(
            '$total',
            style: OdysseyType.sans(
              13,
              color: AppColors.muted,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Replying to Niran ×", above the comment box.
class _ReplyingTo extends StatelessWidget {
  const _ReplyingTo({required this.name, required this.onCancel});

  final String name;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
      child: Row(
        children: [
          Icon(Icons.reply_rounded, size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Replying to $name',
              style: OdysseyType.sans(
                13,
                color: AppColors.muted,
                weight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            onPressed: onCancel,
            tooltip: 'Cancel reply',
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.muted,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          ),
        ],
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
              AppButton(
                label: chosen.isEmpty
                    ? 'Done'
                    : 'Done · ${chosen.length} chosen',
                onPressed: () => Navigator.of(sheet).pop(chosen.toList()),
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
