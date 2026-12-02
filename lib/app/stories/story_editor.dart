import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/categories.dart';
import '../../widgets/kit.dart';
import '../../widgets/photo.dart';
import '../../widgets/photo_tools.dart';
import '../../widgets/rich_text.dart';
import '../shared/interactions.dart';
import '../shared/pin_place_screen.dart';
import '../../widgets/ui.dart';

/// Starts a new story the Odyssey way: pin where it happened first, then
/// write. Pinning happens right on the Map tab, from anywhere in the app.
Future<void> startStory(BuildContext context) async {
  Navigator.of(context).popUntil((r) => r.isFirst);
  AppStore.instance.pinOnMap();
}

/// Writes a story about a place pinned on the map.
Future<void> writeStoryAt(BuildContext context, PinnedPlace place) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => StoryEditor(place: place)));

/// Opens a story you wrote, or co-wrote, to edit.
Future<void> editStory(BuildContext context, Story story) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => StoryEditor(story: story)));
}

/// One piece of the body while it's being written.
sealed class _Draft {
  _Draft();
  final key = UniqueKey();
}

class _TextDraft extends _Draft {
  _TextDraft([String text = '', this.align = ParagraphAlign.left])
    : controller = EmphasisController(text: text),
      focus = FocusNode();
  final EmphasisController controller;
  final FocusNode focus;
  ParagraphAlign align;
}

class _ImageDraft extends _Draft {
  _ImageDraft(this.photo, [String caption = ''])
    : caption = TextEditingController(text: caption);
  Photo photo;
  final TextEditingController caption;
}

/// Write a story like an article: a cover, a title and subtitle for its
/// card, what it's about, and a body where photos can go between any
/// paragraphs. Select words to make them **bold** or *italic*; line any
/// paragraph up left, centre, right or justified.
class StoryEditor extends StatefulWidget {
  const StoryEditor({super.key, this.story, this.place})
    : assert(story != null || place != null);

  final Story? story;
  final PinnedPlace? place;

  @override
  State<StoryEditor> createState() => _StoryEditorState();
}

class _StoryEditorState extends State<StoryEditor> {
  final _store = AppStore.instance;
  late final _title = TextEditingController(text: widget.story?.title ?? '');
  late final _subtitle = TextEditingController(
    text: widget.story?.subtitle ?? '',
  );
  late Photo? _cover = widget.story?.cover;
  late String _place = widget.story?.place ?? widget.place!.name;
  late LatLng _point = widget.story?.point ?? widget.place!.point;
  late List<String> _with = [...?widget.story?.collaboratorIds];
  late List<PostCategory> _categories = [...?widget.story?.categories];
  late final List<_Draft> _blocks = _initialBlocks();
  int _focused = 0;
  bool _dirty = false;

  bool get _editing => widget.story != null;

  List<_Draft> _initialBlocks() {
    final story = widget.story;
    final blocks = <_Draft>[
      if (story != null)
        for (final b in story.blocks)
          switch (b) {
            TextBlock t => _TextDraft(t.text, t.align),
            ImageBlock i => _ImageDraft(i.photo, i.caption),
          },
    ];
    if (blocks.isEmpty || blocks.last is _ImageDraft) blocks.add(_TextDraft());
    for (final b in blocks) {
      _watch(b);
    }
    return blocks;
  }

  void _watch(_Draft b) {
    if (b is _TextDraft) {
      b.controller.addListener(_changed);
      b.focus.addListener(() {
        if (b.focus.hasFocus) _focused = _blocks.indexOf(b);
        setState(() {});
      });
    } else if (b is _ImageDraft) {
      b.caption.addListener(_changed);
    }
  }

  void _changed() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() => _dirty = true));
    _subtitle.addListener(() => setState(() => _dirty = true));
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    for (final b in _blocks) {
      switch (b) {
        case _TextDraft t:
          t.controller.dispose();
          t.focus.dispose();
        case _ImageDraft i:
          i.caption.dispose();
      }
    }
    super.dispose();
  }

  // Validation ───────────────────────────────────────────────────────────

  bool get _hasText => _blocks.any(
    (b) => b is _TextDraft && b.controller.text.trim().isNotEmpty,
  );

  /// What still stands between this draft and publishing, in plain words.
  List<String> get _missing => [
    if (_cover == null) 'a cover photo',
    if (_title.text.trim().isEmpty) 'a title',
    if (_subtitle.text.trim().isEmpty) 'a subtitle',
    if (_categories.isEmpty) 'a category',
    if (!_hasText) 'some writing',
  ];

  // Editing ──────────────────────────────────────────────────────────────

  _TextDraft? get _focusedText {
    if (_focused < 0 || _focused >= _blocks.length) return null;
    final b = _blocks[_focused];
    return b is _TextDraft ? b : null;
  }

  void _format(String mark) {
    final t = _focusedText;
    if (t == null) {
      toast(context, 'Tap into a paragraph first, then select words.');
      return;
    }
    HapticFeedback.selectionClick();
    t.controller.toggle(mark);
    t.focus.requestFocus();
  }

  /// The next way of lining up the paragraph the cursor is in: left,
  /// centre, right, justified, then left again. When that paragraph shares
  /// its field with others, it's split out so only it changes.
  void _align() {
    final t = _focusedText;
    if (t == null) {
      toast(context, 'Tap into a paragraph first.');
      return;
    }
    HapticFeedback.selectionClick();
    final next = ParagraphAlign
        .values[(t.align.index + 1) % ParagraphAlign.values.length];
    final text = t.controller.text;
    final sel = t.controller.selection;
    final parts = splitParagraph(text, sel.isValid ? sel.start : text.length);
    if (parts.before.isEmpty && parts.after.isEmpty) {
      setState(() {
        t.align = next;
        _dirty = true;
      });
      t.focus.requestFocus();
      return;
    }
    final mid = _TextDraft(parts.current, next);
    setState(() {
      final at = _blocks.indexOf(t);
      final pieces = <_TextDraft>[
        if (parts.before.isNotEmpty) _TextDraft(parts.before, t.align),
        mid,
        if (parts.after.isNotEmpty) _TextDraft(parts.after, t.align),
      ];
      _blocks
        ..removeAt(at)
        ..insertAll(at, pieces);
      for (final b in pieces) {
        _watch(b);
      }
      _focused = _blocks.indexOf(mid);
      _dirty = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      t.controller.dispose();
      t.focus.dispose();
      if (!mounted) return;
      mid.focus.requestFocus();
      mid.controller.selection = TextSelection.collapsed(
        offset: mid.controller.text.length,
      );
    });
  }

  /// Puts photos where the cursor is, splitting the paragraph in two.
  Future<void> _insertPhotos() async {
    final chosen = await showPhotoChooser(context, multiple: true);
    if (chosen == null || chosen.isEmpty || !mounted) return;
    setState(() {
      var at = _focused.clamp(0, _blocks.length - 1);
      final current = _blocks[at];
      final inserted = <_Draft>[for (final p in chosen) _ImageDraft(p)];
      if (current is _TextDraft) {
        final text = current.controller.text;
        final cursor = current.controller.selection.isValid
            ? current.controller.selection.end.clamp(0, text.length)
            : text.length;
        final before = text.substring(0, cursor).trimRight();
        final after = text.substring(cursor).trimLeft();
        current.controller.text = before;
        final rest = _TextDraft(after, current.align);
        inserted.add(rest);
        _blocks.insertAll(at + 1, inserted);
        if (before.isEmpty && at > 0) {
          // Don't leave an empty paragraph behind.
          _blocks.removeAt(at);
          at--;
        }
      } else {
        inserted.add(_TextDraft());
        _blocks.insertAll(at + 1, inserted);
      }
      for (final b in inserted) {
        _watch(b);
      }
      _dirty = true;
    });
  }

  void _moveImage(_ImageDraft img, int delta) {
    final i = _blocks.indexOf(img);
    final j = i + delta;
    if (j < 0 || j >= _blocks.length) return;
    setState(() {
      _blocks
        ..removeAt(i)
        ..insert(j, img);
      _dirty = true;
    });
  }

  void _removeImage(_ImageDraft img) {
    final i = _blocks.indexOf(img);
    setState(() {
      _blocks.removeAt(i);
      // Join the paragraphs either side back together.
      if (i > 0 &&
          i < _blocks.length &&
          _blocks[i - 1] is _TextDraft &&
          _blocks[i] is _TextDraft) {
        final a = _blocks[i - 1] as _TextDraft;
        final b = _blocks[i] as _TextDraft;
        final joined = [
          a.controller.text,
          b.controller.text,
        ].where((t) => t.trim().isNotEmpty).join('\n\n');
        a.controller.text = joined;
        _blocks.removeAt(i);
      }
      if (_blocks.isEmpty) {
        final t = _TextDraft();
        _watch(t);
        _blocks.add(t);
      }
      _dirty = true;
    });
    toast(context, 'Photo removed from the story.');
  }

  Future<void> _chooseCover() async {
    final chosen = await showPhotoChooser(context, multiple: false);
    if (chosen == null || chosen.isEmpty) return;
    setState(() {
      _cover = chosen.first;
      _dirty = true;
    });
  }

  Future<void> _changePlace() async {
    final place = await pickPlace(
      context,
      title: 'Move the pin',
      action: 'Use this place',
      initial: PinnedPlace(_point, _place),
    );
    if (place == null) return;
    setState(() {
      _point = place.point;
      _place = place.name;
      _dirty = true;
    });
  }

  Future<void> _chooseWriters() async {
    final picked = await pickFriends(
      context,
      title: 'Write it with friends',
      selected: _with,
    );
    if (picked == null) return;
    setState(() {
      _with = picked;
      _dirty = true;
    });
  }

  // Saving ───────────────────────────────────────────────────────────────

  List<Block> _body() => joinParagraphs(
    [
      for (final b in _blocks)
        switch (b) {
          _TextDraft t when t.controller.text.trim().isNotEmpty => TextBlock(
            t.controller.text.trim(),
            align: t.align,
          ),
          _ImageDraft i => ImageBlock(i.photo, caption: i.caption.text.trim()),
          _ => null,
        },
    ].nonNulls.toList(),
  );

  void _save({required bool publish}) {
    final existing = widget.story;
    final title = _title.text.trim();
    final now = DateTime.now();
    final story = Story(
      id: existing?.id ?? _store.newId('s'),
      authorId: existing?.authorId ?? 'me',
      collaboratorIds: _with,
      categories: _categories,
      title: title.isEmpty ? 'Untitled story' : title,
      subtitle: _subtitle.text.trim(),
      cover: _cover ?? Photos.coverFor(title),
      blocks: _body(),
      place: _place,
      point: _point,
      createdAt: existing?.createdAt ?? now,
      published: publish || (existing?.published ?? false),
      postedAt: publish && !(existing?.published ?? false) ? now : null,
    );
    _store.saveStory(story);
    HapticFeedback.mediumImpact();
    _dirty = false;
    Navigator.of(context).pop();
    toast(
      context,
      publish
          ? (existing?.published ?? false
                ? 'Story updated.'
                : 'Published. It\'s on Home and on the map.')
          : 'Draft saved. Find it in Stories.',
    );
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    return confirmAction(
      context,
      title: 'Leave without saving?',
      body:
          'Your changes to this story will be lost. Save it as a draft '
          'to keep them.',
      action: 'Discard changes',
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = _missing;
    final canPublish = missing.isEmpty;
    final published = widget.story?.published ?? false;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) {
          _dirty = false;
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.canvas,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_editing)
                Text(
                  'Step 2 of 2',
                  style: OdysseyType.sans(12, color: AppColors.muted),
                ),
              Text(
                _editing ? 'Edit story' : 'Write',
                style: OdysseyType.sans(
                  17,
                  color: AppColors.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            if (!published)
              TextButton(
                onPressed: () => _save(publish: false),
                child: Text(
                  'Save draft',
                  style: OdysseyType.sans(
                    14,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 12, left: 4),
              child: AppButton(
                label: published ? 'Update' : 'Publish',
                expand: false,
                onPressed: canPublish ? () => _save(publish: true) : null,
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  _PlaceRow(place: _place, onChange: _changePlace),
                  const SizedBox(height: 16),
                  _CoverPicker(cover: _cover, onTap: _chooseCover),
                  const SizedBox(height: 20),
                  _Label('Title', required: true),
                  TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.words,
                    maxLines: null,
                    style: OdysseyType.display(
                      30,
                      color: AppColors.ink,
                      weight: FontWeight.w600,
                      height: 1.15,
                    ),
                    decoration: _bare('e.g. Sunrise Over the Chocolate Hills'),
                  ),
                  const SizedBox(height: 8),
                  _Label(
                    'Subtitle — shown on the story\'s card',
                    required: true,
                  ),
                  TextField(
                    controller: _subtitle,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    style: OdysseyType.display(
                      19,
                      color: AppColors.body,
                      italic: true,
                      height: 1.35,
                    ),
                    decoration: _bare('One line on what the story is about'),
                  ),
                  const SizedBox(height: 16),
                  _Label(
                    'What\'s it about? Pick up to ${PostCategory.most}',
                    required: true,
                  ),
                  const SizedBox(height: 8),
                  CategoryPicker(
                    selected: _categories,
                    onChanged: (v) => setState(() {
                      _categories = v;
                      _dirty = true;
                    }),
                  ),
                  const Divider(height: 32),
                  _Label('Your story', required: true),
                  const SizedBox(height: 4),
                  for (final b in _blocks)
                    switch (b) {
                      _TextDraft t => TextField(
                        key: t.key,
                        controller: t.controller,
                        focusNode: t.focus,
                        maxLines: null,
                        minLines: _blocks.length == 1 ? 6 : 2,
                        textAlign: textAlignOf(t.align),
                        textCapitalization: TextCapitalization.sentences,
                        style: OdysseyType.display(
                          19,
                          color: AppColors.ink,
                          height: 1.55,
                        ),
                        decoration: _bare(
                          _blocks.indexOf(t) == 0
                              ? 'Start with the moment you remember first…'
                              : 'Keep writing…',
                        ),
                      ),
                      _ImageDraft i => _ImageBlockEditor(
                        key: i.key,
                        draft: i,
                        canMoveUp: _blocks.indexOf(i) > 0,
                        canMoveDown: _blocks.indexOf(i) < _blocks.length - 1,
                        onMove: (d) => _moveImage(i, d),
                        onRemove: () => _removeImage(i),
                      ),
                    },
                  const Divider(height: 32),
                  _WritersRow(ids: _with, onTap: _chooseWriters),
                  const SizedBox(height: 16),
                  if (missing.isNotEmpty)
                    _Missing(items: missing)
                  else
                    Text(
                      published
                          ? 'Ready. Update to save your changes.'
                          : 'Ready to publish. It will show on Home and on the '
                                'map, at $_place.',
                      style: OdysseyType.sans(13.5, color: AppColors.sageInk),
                    ),
                ],
              ),
            ),
            _Toolbar(
              enabled: _focusedText != null,
              align: _focusedText?.align ?? ParagraphAlign.left,
              onBold: () => _format('**'),
              onItalic: () => _format('*'),
              onAlign: _align,
              onPhoto: _insertPhotos,
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _bare(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: OdysseyType.display(
      19,
      color: AppColors.muted.withValues(alpha: 0.7),
      italic: true,
    ),
    border: InputBorder.none,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: text,
        children: [
          if (required)
            TextSpan(
              text: '  Required',
              style: OdysseyType.sans(12, color: AppColors.muted),
            ),
        ],
      ),
      style: OdysseyType.sans(
        13,
        color: AppColors.body,
        weight: FontWeight.w600,
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.onChange});

  final String place;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      color: AppColors.sage,
      onTap: onChange,
      child: Row(
        children: [
          Icon(Icons.location_on, color: AppColors.sageInk, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'Pinned at ',
                children: [
                  TextSpan(
                    text: place,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              style: OdysseyType.sans(14, color: AppColors.sageInk),
            ),
          ),
          TextButton(
            onPressed: onChange,
            child: Text(
              'Change',
              style: OdysseyType.sans(
                14,
                color: AppColors.ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverPicker extends StatelessWidget {
  const _CoverPicker({required this.cover, required this.onTap});

  final Photo? cover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = cover;
    return Semantics(
      button: true,
      label: photo == null ? 'Choose a cover photo' : 'Change the cover photo',
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: photo == null
                ? Container(
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.line, width: 1.5),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 32,
                          color: AppColors.ink,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose a cover photo',
                          style: OdysseyType.sans(
                            15,
                            color: AppColors.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'It leads your story on its card',
                          style: OdysseyType.sans(13, color: AppColors.muted),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      PhotoImage(photo),
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.swap_horiz,
                                size: 16,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Change cover',
                                style: OdysseyType.sans(
                                  13,
                                  color: AppColors.ink,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ],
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
}

class _ImageBlockEditor extends StatelessWidget {
  const _ImageBlockEditor({
    super.key,
    required this.draft,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMove,
    required this.onRemove,
  });

  final _ImageDraft draft;
  final bool canMoveUp;
  final bool canMoveDown;
  final ValueChanged<int> onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 3 / 2,
              child: PhotoImage(draft.photo),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: draft.caption,
                  textCapitalization: TextCapitalization.sentences,
                  style: OdysseyType.sans(13.5, color: AppColors.body),
                  decoration: InputDecoration(
                    hintText: 'Add a caption (optional)',
                    hintStyle: OdysseyType.sans(13.5, color: AppColors.muted),
                    border: InputBorder.none,
                  ),
                ),
              ),
              IconButton(
                onPressed: canMoveUp ? () => onMove(-1) : null,
                tooltip: 'Move photo up',
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
              IconButton(
                onPressed: canMoveDown ? () => onMove(1) : null,
                tooltip: 'Move photo down',
                icon: const Icon(Icons.arrow_downward_rounded),
              ),
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove photo',
                icon: const Icon(Icons.delete_outline),
                color: AppColors.alert,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WritersRow extends StatelessWidget {
  const _WritersRow({required this.ids, required this.onTap});

  final List<String> ids;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final people = [for (final id in ids) store.person(id)];
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          if (people.isEmpty)
            const IconTile(Icons.group_add_outlined, size: 44)
          else
            AvatarStack(people, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  people.isEmpty ? 'Write it with a friend' : 'Written with',
                  style: OdysseyType.sans(
                    15,
                    color: AppColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  people.isEmpty
                      ? 'Their name goes on the story next to yours.'
                      : people.map((p) => p.firstName).join(', '),
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final list = items.length == 1
        ? items.first
        : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'To publish, add $list. You can save a draft any time.',
            style: OdysseyType.sans(13.5, color: AppColors.body, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// Bold, italic, alignment and photo, kept just above the keyboard.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.enabled,
    required this.align,
    required this.onBold,
    required this.onItalic,
    required this.onAlign,
    required this.onPhoto,
  });

  final bool enabled;

  /// How the paragraph with the cursor lines up; tapping Align moves on.
  final ParagraphAlign align;
  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onAlign;
  final VoidCallback onPhoto;

  static const _alignIcons = {
    ParagraphAlign.left: Icons.format_align_left_rounded,
    ParagraphAlign.center: Icons.format_align_center_rounded,
    ParagraphAlign.right: Icons.format_align_right_rounded,
    ParagraphAlign.justify: Icons.format_align_justify_rounded,
  };
  static const _alignNames = {
    ParagraphAlign.left: 'Left',
    ParagraphAlign.center: 'Center',
    ParagraphAlign.right: 'Right',
    ParagraphAlign.justify: 'Justify',
  };

  @override
  Widget build(BuildContext context) {
    Widget tool(Widget icon, String label, VoidCallback onTap, {String? tip}) =>
        Expanded(
          child: Tooltip(
            message: tip ?? label,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                height: 52,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: OdysseyType.sans(
                        13,
                        color: AppColors.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Material(
      color: AppColors.card,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              tool(
                Icon(Icons.format_bold_rounded, color: AppColors.ink),
                'Bold',
                onBold,
              ),
              tool(
                Icon(Icons.format_italic_rounded, color: AppColors.ink),
                'Italic',
                onItalic,
              ),
              tool(
                Icon(_alignIcons[align], color: AppColors.ink),
                _alignNames[align]!,
                onAlign,
                tip:
                    'Line up the paragraph: ${_alignNames[align]}. Tap to '
                    'change.',
              ),
              tool(
                Icon(Icons.add_photo_alternate_outlined, color: AppColors.ink),
                'Photo',
                onPhoto,
                tip: 'Put a photo where the cursor is',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
