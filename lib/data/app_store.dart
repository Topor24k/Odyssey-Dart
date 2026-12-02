import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart'
    show MapAccount, MapCloud, SocialMapState;

import '../widgets/photo.dart';
import 'backend.dart';
import 'intro_prefs.dart';
import 'models.dart';
import 'remote.dart';

export 'remote.dart' show FriendStatus, ReportTarget;

/// What a reminder card on Home asks you to do.
enum NudgeKind { documentDay, postPlan, finishDraft }

/// A gentle reminder: a day to write up, a trip to post, a draft to finish.
class Nudge {
  const Nudge({
    required this.kind,
    required this.id,
    required this.title,
    required this.body,
    required this.action,
    this.planId,
    this.dayIndex,
    this.storyId,
  });

  final NudgeKind kind;

  /// Stable, so a dismissed reminder stays dismissed.
  final String id;
  final String title;
  final String body;
  final String action;
  final String? planId;
  final int? dayIndex;
  final String? storyId;
}

/// Everything in the app: stories, plans, your schedule, reactions,
/// comments, saves and friends — loaded from Supabase after signing in.
///
/// Changes show at once and are saved in the background: each story, plan
/// or schedule item has its own queue, so saves land in order and only the
/// latest version is written. If a save fails, [problem] says so.
class AppStore extends ChangeNotifier {
  AppStore._();

  static final instance = AppStore._();

  /// Where data is loaded from and saved to. Tests swap in [OfflineRemote].
  Remote remote = SupabaseRemote();

  /// The bottom-bar tab: Home or Map.
  final tab = ValueNotifier<int>(0);

  /// Set to a story's or plan's id to ask the map to show it.
  final mapFocus = ValueNotifier<String?>(null);

  /// Set to ask the map to start placing a new story's pin.
  final pinRequested = ValueNotifier<bool>(false);

  /// When reminders appear. Loaded from the phone on sign in.
  final reminders = ValueNotifier<ReminderSettings>(const ReminderSettings());

  /// The last thing that went wrong, as a message to show. The app shell
  /// shows it and clears it.
  final problem = ValueNotifier<String?>(null);

  /// A notification that just arrived, for the app shell to announce.
  final incoming = ValueNotifier<AppNotification?>(null);

  bool _loading = false;
  bool _loaded = false;

  /// True while the journal is (re)loading.
  bool get loading => _loading;

  /// True once the journal has loaded at least once since signing in.
  bool get loaded => _loaded;

  String get userName => me.name;

  DateTime get today => DateUtils.dateOnly(DateTime.now());

  /// A new id for anything that gets saved.
  String newId([String _ = '']) => newUuid();

  // Loading ──────────────────────────────────────────────────────────────

  /// Loads everything for the signed-in person. Safe to call again to
  /// refresh.
  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      final s = await remote.load();
      _me = s.me;
      _people
        ..clear()
        ..addAll(s.people);
      _stories
        ..clear()
        ..addAll(s.stories);
      _plans
        ..clear()
        ..addAll(s.plans);
      _schedule
        ..clear()
        ..addAll(s.schedule);
      _friends
        ..clear()
        ..addAll(s.friends);
      _reactions
        ..clear()
        ..addAll({
          for (final e in s.reactions.entries) e.key: {...e.value},
        });
      _comments
        ..clear()
        ..addAll({
          for (final e in s.comments.entries) e.key: [...e.value],
        });
      _commentReactions
        ..clear()
        ..addAll({
          for (final e in s.commentReactions.entries) e.key: {...e.value},
        });
      _saved
        ..clear()
        ..addAll(s.saved);
      _blocked
        ..clear()
        ..addAll(s.blocked);
      _address = s.address;
      _notifications
        ..clear()
        ..addAll(s.notifications);
      _stopWatching?.call();
      _stopWatching = remote.watchNotifications(_onNotification);
      _loaded = true;
      // Map pins, photos, visited countries and trails follow the account.
      final cloud = remote.mapCloud;
      if (cloud != null) {
        unawaited(MapAccount.signIn(cloud).then((_) => _syncMapFriends()));
      }
    } on Object catch (e) {
      _report(e, 'Couldn\'t load your journal. Pull down on Home to retry.');
    } finally {
      _loading = false;
      notifyListeners();
    }
    reminders.value = await ReminderPrefs.load();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    _syncMapFriends();
  }

  /// Tells the map who your friends are, so their shared photos show with
  /// their names. Only while the map is saving to your account.
  void _syncMapFriends() {
    if (MapCloud.current == null) return;
    SocialMapState.shared.setFriends({
      for (final p in friends) p.id: p.firstName,
    });
  }

  /// Forgets everything, e.g. after signing out.
  void reset() {
    _me = null;
    _loaded = false;
    _people.clear();
    _directory.clear();
    _stories.clear();
    _plans.clear();
    _schedule.clear();
    _friends.clear();
    _reactions.clear();
    _comments.clear();
    _commentReactions.clear();
    _saved.clear();
    _blocked.clear();
    _dismissed.clear();
    _notifications.clear();
    _address = const Address();
    _stopWatching?.call();
    _stopWatching = null;
    tab.value = 0;
    notifyListeners();
  }

  Future<void> signOut() async {
    // Map data still waiting goes up first, then leaves this phone.
    await MapAccount.signOut();
    await AuthService.signOut();
    reset();
  }

  void setReminders(ReminderSettings settings) {
    reminders.value = settings;
    ReminderPrefs.save(settings);
    notifyListeners();
  }

  // Saving ───────────────────────────────────────────────────────────────

  final Map<String, Future<void>> _queues = {};
  final Set<String> _waiting = {};

  /// Runs [save] after any save already queued under [key]. While one is
  /// waiting its turn, more calls add nothing: [save] reads the latest
  /// state when it runs, so one write covers them all.
  void _sync(String key, Future<void> Function() save, {String? failure}) {
    if (!_waiting.add(key)) return;
    _queues[key] = (_queues[key] ?? Future.value()).then((_) async {
      _waiting.remove(key);
      try {
        await save();
      } on Object catch (e) {
        _report(
          e,
          failure ?? 'Couldn\'t save that change. Check your connection.',
        );
      }
    });
  }

  /// Waits for every queued save, e.g. before signing out.
  Future<void> flush() => Future.wait(_queues.values);

  void _report(Object error, String message) {
    debugPrint('Odyssey: $error');
    final explained = AuthService.explain(error);
    problem.value = explained.startsWith('No connection') ? explained : message;
  }

  // Photos picked on the phone are uploaded once, then reused.
  final _uploads = Expando<Future<String>>();

  Future<Photo> _uploaded(Photo photo) async {
    final bytes = photo.bytes;
    if (bytes == null) return photo;
    final pending = _uploads[bytes] ??= remote.upload(bytes);
    try {
      return Photo.network(await pending);
    } on Object {
      _uploads[bytes] = null; // Try again on the next save.
      rethrow;
    }
  }

  Future<List<Photo>> _uploadedAll(List<Photo> photos) =>
      Future.wait(photos.map(_uploaded));

  // People ───────────────────────────────────────────────────────────────

  Person? _me;
  final Map<String, Person> _people = {};
  final List<Person> _directory = [];

  Person get me {
    final base =
        _me ??
        Person(
          id: 'me',
          name: 'Wayfarer',
          handle: '@wayfarer',
          base: '',
          bio: '',
          tint: Person.tintFor('me'),
          style: 'Wayfarer',
        );
    return base.copyWith(friends: friendCount);
  }

  Person person(String id) =>
      id == 'me' ? me : (_people[id] ?? Person.unknown(id));

  /// Saves your profile: new photos are uploaded first. Throws if it
  /// couldn't be saved, so the edit screen can say so and keep your edits.
  Future<void> updateProfile({
    String? name,
    String? location,
    String? bio,
    String? style,
    Photo? avatar,
    bool removeAvatar = false,
    Photo? cover,
    Address? address,
  }) async {
    final before = _me ?? me;
    if (address != null) location = address.publicLabel;
    var next = before.copyWith(
      name: name,
      base: location,
      bio: bio,
      style: style,
      avatar: avatar,
      clearAvatar: removeAvatar,
      cover: cover,
    );
    final uploadedAvatar = next.avatar == null
        ? null
        : await _uploaded(next.avatar!);
    next = next.copyWith(
      avatar: uploadedAvatar,
      clearAvatar: uploadedAvatar == null,
      cover: await _uploaded(next.cover),
    );
    await remote.saveProfile(next);
    _me = next;
    if (address != null && address != _address) {
      await remote.saveAddress(address);
      _address = address;
    }
    notifyListeners();
  }

  Address _address = const Address();

  /// Your full address — private to you.
  Address get myAddress => _address;

  /// Travellers to discover, for Community. Empty until [loadDirectory].
  List<Person> get directory => [
    for (final p in _directory)
      if (!isBlocked(p.id)) p,
  ];

  Future<void> loadDirectory() async {
    try {
      final people = await remote.directory();
      _directory
        ..clear()
        ..addAll(people);
      for (final p in people) {
        _people[p.id] = p;
      }
      notifyListeners();
    } on Object catch (e) {
      _report(e, 'Couldn\'t load travellers. Pull down to try again.');
    }
  }

  // Stories ──────────────────────────────────────────────────────────────

  final List<Story> _stories = [];

  Story? story(String id) => _stories.where((s) => s.id == id).firstOrNull;

  /// Published stories, newest first — none by people you've blocked.
  List<Story> get publishedStories =>
      _stories.where((s) => s.published && !s.writerIds.any(isBlocked)).toList()
        ..sort((a, b) => b.postedAt.compareTo(a.postedAt));

  /// Stories you wrote or co-wrote, newest first.
  List<Story> get myStories =>
      _stories.where((s) => s.writerIds.contains('me')).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Adds a new story or replaces the one with the same id.
  void saveStory(Story story) {
    final i = _stories.indexWhere((s) => s.id == story.id);
    i >= 0 ? _stories[i] = story : _stories.add(story);
    notifyListeners();
    _syncStory(story.id);
  }

  /// Takes a story away; returns it so it can be put back.
  Story? deleteStory(String id) {
    final i = _stories.indexWhere((s) => s.id == id);
    if (i < 0) return null;
    final removed = _stories.removeAt(i);
    notifyListeners();
    _syncStory(id);
    return removed;
  }

  void _syncStory(String id) => _sync('story:$id', () async {
    final s = story(id);
    if (s == null) return remote.deleteStory(id);
    // Upload any photos picked on the phone, then save the story with
    // their links (and keep those, so they aren't uploaded again).
    final cover = await _uploaded(s.cover);
    final blocks = [
      for (final b in s.blocks)
        b is ImageBlock
            ? ImageBlock(await _uploaded(b.photo), caption: b.caption)
            : b,
    ];
    final saved = s.copyWith(cover: cover, blocks: blocks);
    final i = _stories.indexWhere((x) => x.id == id);
    if (i >= 0 && identical(_stories[i], s)) _stories[i] = saved;
    await remote.saveStory(saved);
  }, failure: 'Couldn\'t save your story. It\'s kept here; try again.');

  // Plans ────────────────────────────────────────────────────────────────

  final List<TripPlan> _plans = [];

  TripPlan? plan(String id) => _plans.where((p) => p.id == id).firstOrNull;

  /// Your own plans: under way first, then back home, coming up, posted.
  List<TripPlan> get myPlans {
    int rank(TripPlan p) => switch (p.stage(today)) {
      PlanStage.travelling => 0,
      PlanStage.travelled => 1,
      PlanStage.upcoming => 2,
      PlanStage.posted => 3,
    };
    return _plans.where((p) => p.authorId == 'me').toList()..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.start.compareTo(b.start);
    });
  }

  List<TripPlan> get postedPlans =>
      _plans.where((p) => p.posted && !isBlocked(p.authorId)).toList();

  TripPlan createPlan({
    required String title,
    required DateTime start,
    required int dayCount,
    required Photo cover,
    List<String> companionIds = const [],
  }) {
    final plan = TripPlan(
      id: newId(),
      authorId: 'me',
      title: title,
      summary: '',
      cover: cover,
      start: DateUtils.dateOnly(start),
      companionIds: companionIds,
      days: [for (var i = 0; i < dayCount; i++) PlanDay(id: newId())],
    );
    _plans.add(plan);
    notifyListeners();
    _syncPlan(plan.id);
    return plan;
  }

  void _update(String planId, TripPlan Function(TripPlan p) change) {
    final i = _plans.indexWhere((p) => p.id == planId);
    if (i < 0 || _plans[i].posted) return; // Posted plans are settled.
    _plans[i] = change(_plans[i]);
    notifyListeners();
    _syncPlan(planId);
  }

  void _syncPlan(String id) => _sync('plan:$id', () async {
    final p = plan(id);
    if (p == null) return remote.deletePlan(id);
    final cover = await _uploaded(p.cover);
    final days = [
      for (final d in p.days)
        d.photos.any((ph) => ph.isPicked)
            ? d.copyWith(photos: await _uploadedAll(d.photos))
            : d,
    ];
    final saved = p.copyWith(cover: cover, days: days);
    final i = _plans.indexWhere((x) => x.id == id);
    if (i >= 0 && identical(_plans[i], p)) _plans[i] = saved;
    await remote.savePlan(saved);
  }, failure: 'Couldn\'t save your plan. It\'s kept here; try again.');

  void editPlan(
    String planId, {
    String? title,
    String? summary,
    Photo? cover,
    List<String>? companionIds,
  }) => _update(
    planId,
    (p) => p.copyWith(
      title: title,
      summary: summary,
      cover: cover,
      companionIds: companionIds,
    ),
  );

  /// Moves the whole trip; every day keeps its place in the itinerary.
  void movePlanStart(String planId, DateTime start) =>
      _update(planId, (p) => p.copyWith(start: DateUtils.dateOnly(start)));

  /// Moves a day to another position. Day numbers and dates follow.
  void moveDay(String planId, int from, int to) => _update(planId, (p) {
    final days = [...p.days];
    final day = days.removeAt(from);
    days.insert(to.clamp(0, days.length), day);
    return p.copyWith(days: days);
  });

  void addDay(String planId) => _update(
    planId,
    (p) => p.copyWith(
      days: [
        ...p.days,
        PlanDay(id: newId()),
      ],
    ),
  );

  void removeDay(String planId, int index) => _update(planId, (p) {
    if (p.days.length <= 1) return p;
    return p.copyWith(days: [...p.days]..removeAt(index));
  });

  void _changeDay(String planId, int index, PlanDay Function(PlanDay d) f) =>
      _update(planId, (p) {
        final days = [...p.days];
        days[index] = f(days[index]);
        return p.copyWith(days: days);
      });

  void addStop(String planId, int dayIndex, Stop stop) => _changeDay(
    planId,
    dayIndex,
    (d) => d.copyWith(stops: [...d.stops, stop]),
  );

  /// Saves an edited stop on [dayIndex] — which may be a different day from
  /// the one it was on.
  void saveStop(String planId, int dayIndex, Stop stop) => _update(planId, (p) {
    final days = [
      for (final d in p.days)
        d.copyWith(stops: d.stops.where((s) => s.id != stop.id).toList()),
    ];
    days[dayIndex] = days[dayIndex].copyWith(
      stops: [...days[dayIndex].stops, stop],
    );
    return p.copyWith(days: days);
  });

  void removeStop(String planId, String stopId) => _update(
    planId,
    (p) => p.copyWith(
      days: [
        for (final d in p.days)
          d.copyWith(stops: d.stops.where((s) => s.id != stopId).toList()),
      ],
    ),
  );

  void documentDay(
    String planId,
    int dayIndex, {
    required String note,
    required List<Photo> photos,
  }) => _changeDay(
    planId,
    dayIndex,
    (d) => d.copyWith(note: note, photos: photos),
  );

  /// Puts a travelled plan on the feed. After this it can't be changed.
  void postPlan(String planId) {
    final i = _plans.indexWhere((p) => p.id == planId);
    if (i < 0 || !_plans[i].canPost(DateTime.now())) return;
    _plans[i] = _plans[i].copyWith(posted: true, postedAt: DateTime.now());
    notifyListeners();
    _syncPlan(planId);
  }

  /// Copies someone's itinerary into your plans, starting next week. Their
  /// notes and photos stay theirs.
  TripPlan copyPlan(String planId) {
    final source = plan(planId)!;
    final copy = TripPlan(
      id: newId(),
      authorId: 'me',
      title: source.title,
      summary: source.summary,
      cover: source.cover,
      start: today.add(const Duration(days: 7)),
      copiedFrom: source.id,
      days: [
        for (final d in source.days)
          PlanDay(id: newId(), stops: [for (final s in d.stops) s]),
      ],
    );
    _plans.add(copy);
    notifyListeners();
    _syncPlan(copy.id);
    return copy;
  }

  TripPlan? deletePlan(String planId) {
    final i = _plans.indexWhere((p) => p.id == planId);
    if (i < 0) return null;
    final removed = _plans.removeAt(i);
    notifyListeners();
    _syncPlan(planId);
    return removed;
  }

  /// Puts a plan back as it was — after a delete, or an undo.
  void restorePlan(TripPlan plan) {
    final i = _plans.indexWhere((p) => p.id == plan.id);
    i >= 0 ? _plans[i] = plan : _plans.add(plan);
    notifyListeners();
    _syncPlan(plan.id);
  }

  /// Your plans' days that fall on [day].
  List<(TripPlan, int)> planDaysOn(DateTime day) => [
    for (final p in _plans.where((p) => p.authorId == 'me'))
      for (var i = 0; i < p.days.length; i++)
        if (DateUtils.isSameDay(p.dateOf(i), day)) (p, i),
  ];

  // Feed ─────────────────────────────────────────────────────────────────

  /// Published stories and posted plans, newest first.
  List<Shareable> get feed =>
      <Shareable>[...publishedStories, ...postedPlans]
        ..sort((a, b) => b.postedAt.compareTo(a.postedAt));

  Shareable? post(String id) => story(id) ?? plan(id);

  /// Post id → who reacted → how.
  final Map<String, Map<String, Reaction>> _reactions = {};
  final Map<String, List<Comment>> _comments = {};
  final Map<String, Map<String, Reaction>> _commentReactions = {};
  final Set<String> _saved = {};

  Reaction? reactionOf(String postId) => _reactions[postId]?['me'];

  /// Sets your reaction, or clears it with null.
  void react(String postId, Reaction? reaction) {
    final map = _reactions[postId] ??= {};
    reaction == null ? map.remove('me') : map['me'] = reaction;
    notifyListeners();
    _sync(
      'react:$postId',
      () => remote.setReaction(postId, reactionOf(postId)),
    );
  }

  Map<Reaction, int> reactionCounts(String postId) =>
      _count(_reactions[postId]);

  int totalReactions(String postId) => _reactions[postId]?.length ?? 0;

  static Map<Reaction, int> _count(Map<String, Reaction>? byPerson) {
    final counts = <Reaction, int>{};
    for (final r in byPerson?.values ?? const <Reaction>[]) {
      counts[r] = (counts[r] ?? 0) + 1;
    }
    return counts;
  }

  /// Every comment on a post, replies included, oldest first — none by
  /// people you've blocked.
  List<Comment> comments(String postId) => [
    for (final c in _comments[postId] ?? const <Comment>[])
      if (!isBlocked(c.authorId)) c,
  ];

  /// Deletes your comment, and the replies under it.
  void deleteComment(String postId, String commentId) {
    final list = _comments[postId];
    if (list == null) return;
    list.removeWhere((c) => c.id == commentId || c.parentId == commentId);
    notifyListeners();
    _sync(
      'comment:$commentId',
      () => remote.deleteComment(commentId),
      failure: 'Couldn\'t delete your comment. Check your connection.',
    );
  }

  /// The comments that start a thread, oldest first.
  List<Comment> threads(String postId) => [
    for (final c in comments(postId))
      if (!c.isReply) c,
  ];

  /// The replies under [commentId], oldest first.
  List<Comment> replies(String postId, String commentId) => [
    for (final c in comments(postId))
      if (c.parentId == commentId) c,
  ];

  /// Adds your comment. Pass [replyTo] to answer a comment: the reply joins
  /// that comment's thread, even when answering a reply.
  Comment addComment(String postId, String text, {String? replyTo}) {
    final list = _comments[postId] ??= [];
    String? parentId;
    if (replyTo != null) {
      final target = list.firstWhere((c) => c.id == replyTo);
      parentId = target.parentId ?? target.id;
    }
    final comment = Comment(
      id: newId(),
      authorId: 'me',
      text: text,
      at: DateTime.now(),
      parentId: parentId,
    );
    list.add(comment);
    notifyListeners();
    _sync(
      'comment:${comment.id}',
      () => remote.addComment(postId, comment),
      failure: 'Couldn\'t post your comment. Check your connection.',
    );
    return comment;
  }

  Reaction? commentReactionOf(String commentId) =>
      _commentReactions[commentId]?['me'];

  /// Sets your reaction to a comment, or clears it with null.
  void reactToComment(String commentId, Reaction? reaction) {
    final map = _commentReactions[commentId] ??= {};
    reaction == null ? map.remove('me') : map['me'] = reaction;
    notifyListeners();
    _sync(
      'comment-react:$commentId',
      () => remote.setCommentReaction(commentId, commentReactionOf(commentId)),
    );
  }

  Map<Reaction, int> commentReactionCounts(String commentId) =>
      _count(_commentReactions[commentId]);

  int totalCommentReactions(String commentId) =>
      _commentReactions[commentId]?.length ?? 0;

  bool isSaved(String postId) => _saved.contains(postId);

  void toggleSave(String postId) {
    _saved.contains(postId) ? _saved.remove(postId) : _saved.add(postId);
    notifyListeners();
    _sync('save:$postId', () => remote.setSaved(postId, isSaved(postId)));
  }

  // Schedule ─────────────────────────────────────────────────────────────

  final List<ScheduleItem> _schedule = [];

  ScheduleItem? scheduleItem(String id) =>
      _schedule.where((s) => s.id == id).firstOrNull;

  /// From today on, soonest first.
  List<ScheduleItem> get upcoming =>
      _schedule.where((s) => !s.start.isBefore(today)).toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  /// Before today, most recent first, optionally matching [query] in the
  /// title, place or people's names.
  List<ScheduleItem> archive([String query = '']) {
    final q = query.trim().toLowerCase();
    return _schedule.where((s) {
      if (!s.start.isBefore(today)) return false;
      if (q.isEmpty) return true;
      final names = s.peopleIds.map((id) => person(id).name).join(' ');
      return '${s.title} ${s.place} $names'.toLowerCase().contains(q);
    }).toList()..sort((a, b) => b.start.compareTo(a.start));
  }

  void _syncSchedule(String id) => _sync('schedule:$id', () {
    final item = scheduleItem(id);
    return item == null
        ? remote.deleteScheduleItem(id)
        : remote.saveScheduleItem(item);
  });

  void addScheduleItem(ScheduleItem item) {
    _schedule.add(item);
    notifyListeners();
    _syncSchedule(item.id);
  }

  /// Moves something to a new date and time — it didn't happen, or the
  /// plans changed.
  void moveScheduleItem(String id, DateTime start) {
    final i = _schedule.indexWhere((s) => s.id == id);
    if (i < 0) return;
    _schedule[i] = _schedule[i].copyWith(start: start);
    notifyListeners();
    _syncSchedule(id);
  }

  /// Puts a copy of something on a new date, to do it again.
  ScheduleItem repeatScheduleItem(String id, DateTime start) {
    final copy = scheduleItem(id)!.copyWith(id: newId(), start: start);
    _schedule.add(copy);
    notifyListeners();
    _syncSchedule(copy.id);
    return copy;
  }

  ScheduleItem? removeScheduleItem(String id) {
    final i = _schedule.indexWhere((s) => s.id == id);
    if (i < 0) return null;
    final removed = _schedule.removeAt(i);
    notifyListeners();
    _syncSchedule(id);
    return removed;
  }

  // Reminders ────────────────────────────────────────────────────────────

  final Set<String> _dismissed = {};

  void dismissNudge(String id) {
    _dismissed.add(id);
    notifyListeners();
  }

  /// What's worth a reminder right now, given your reminder settings.
  List<Nudge> get nudges {
    final r = reminders.value;
    final now = DateTime.now();
    final out = <Nudge>[];
    for (final p in _plans.where((p) => p.authorId == 'me' && !p.posted)) {
      if (r.afterEachDay) {
        // The latest day that has come but isn't written up yet.
        for (var i = p.days.length - 1; i >= 0; i--) {
          if (p.canDocument(i, now) && !p.days[i].documented) {
            out.add(
              Nudge(
                kind: NudgeKind.documentDay,
                id: 'doc-${p.days[i].id}',
                title: DateUtils.isSameDay(p.dateOf(i), now)
                    ? 'Day ${i + 1} of ${p.title} is today'
                    : 'Write up Day ${i + 1} of ${p.title}',
                body: 'Add a few lines and photos while it\'s fresh.',
                action: 'Write it up',
                planId: p.id,
                dayIndex: i,
              ),
            );
            break;
          }
        }
      }
      if (r.whenTripEnds && p.stage(now) == PlanStage.travelled) {
        out.add(
          Nudge(
            kind: NudgeKind.postPlan,
            id: 'post-${p.id}',
            title: 'You\'re back from ${p.title}',
            body: 'Post it so others can follow your route.',
            action: 'Review and post',
            planId: p.id,
          ),
        );
      }
    }
    if (r.drafts) {
      for (final s in myStories.where((s) => !s.published)) {
        out.add(
          Nudge(
            kind: NudgeKind.finishDraft,
            id: 'draft-${s.id}',
            title: 'Your draft is waiting',
            body:
                '“${s.title.isEmpty ? 'Untitled' : s.title}” isn\'t '
                'published yet.',
            action: 'Finish it',
            storyId: s.id,
          ),
        );
      }
    }
    return out.where((n) => !_dismissed.contains(n.id)).toList();
  }

  // Friends ──────────────────────────────────────────────────────────────

  final Map<String, FriendStatus> _friends = {};

  FriendStatus statusOf(String personId) =>
      _friends[personId] ?? FriendStatus.none;

  bool isFriend(String personId) => statusOf(personId) == FriendStatus.friends;

  List<Person> get friends => [
    for (final e in _friends.entries)
      if (e.value == FriendStatus.friends && !isBlocked(e.key)) person(e.key),
  ];

  /// People who've asked to be your friend.
  List<Person> get friendRequests => [
    for (final e in _friends.entries)
      if (e.value == FriendStatus.incoming) person(e.key),
  ];

  int get friendCount =>
      _friends.values.where((s) => s == FriendStatus.friends).length;

  /// Asks someone to be your friend — or accepts, if they asked you.
  void addFriend(String personId) {
    final status = statusOf(personId);
    if (status == FriendStatus.friends || status == FriendStatus.requested) {
      return;
    }
    final accepting = status == FriendStatus.incoming;
    _friends[personId] = accepting
        ? FriendStatus.friends
        : FriendStatus.requested;
    notifyListeners();
    _sync(
      'friend:$personId',
      () => accepting
          ? remote.acceptFriend(personId)
          : remote.requestFriend(personId),
    );
  }

  /// Ends a friendship, or withdraws or declines a request.
  void removeFriend(String personId) {
    if (_friends.remove(personId) == null) return;
    notifyListeners();
    _sync('friend:$personId', () => remote.removeFriend(personId));
  }

  // Safety ───────────────────────────────────────────────────────────────

  final Set<String> _blocked = {};

  bool isBlocked(String personId) => _blocked.contains(personId);

  /// People you've blocked, to unblock from your profile.
  List<Person> get blocked => [for (final id in _blocked) person(id)];

  /// Hides everything from [personId] and stops them commenting on,
  /// reacting to or befriending you. Ends any friendship.
  void block(String personId) {
    if (personId == 'me' || !_blocked.add(personId)) return;
    _friends.remove(personId);
    notifyListeners();
    _syncBlock(personId);
  }

  void unblock(String personId) {
    if (!_blocked.remove(personId)) return;
    notifyListeners();
    _syncBlock(personId);
  }

  /// Saves whichever way it ended up, however many taps it took.
  void _syncBlock(String personId) => _sync(
    'block:$personId',
    () =>
        isBlocked(personId) ? remote.block(personId) : remote.unblock(personId),
  );

  /// Sends a report for review. Throws if it couldn't be sent, so the
  /// screen can say so.
  Future<void> report(ReportTarget target, String id, String reason) =>
      remote.report(target, id, reason);

  /// Deletes your account and everything in it, then forgets it here.
  /// Throws if it couldn't be done.
  Future<void> deleteAccount() async {
    await flush();
    await remote.deleteAccount();
    await MapAccount.signOut(send: false);
    reset();
  }

  // Notifications ────────────────────────────────────────────────────────

  final List<AppNotification> _notifications = [];
  void Function()? _stopWatching;

  /// Newest first; none from people you've blocked.
  List<AppNotification> get notifications => [
    for (final n in _notifications)
      if (!isBlocked(n.actorId)) n,
  ];

  int get unreadCount => notifications.where((n) => !n.read).length;

  Future<void> _onNotification(AppNotification n) async {
    if (isBlocked(n.actorId) || _notifications.any((x) => x.id == n.id)) return;
    _notifications.insert(0, n);
    // Keep friendships in step with what just happened.
    if (n.kind == NotificationKind.friendRequest) {
      _friends[n.actorId] = FriendStatus.incoming;
    } else if (n.kind == NotificationKind.friendAccepted) {
      _friends[n.actorId] = FriendStatus.friends;
    }
    if (!_people.containsKey(n.actorId) && n.actorId != 'me') {
      try {
        for (final p in await remote.people([n.actorId])) {
          _people[p.id] = p;
        }
      } on Object catch (e) {
        debugPrint('Odyssey: $e');
      }
    }
    incoming.value = n;
    notifyListeners();
  }

  /// Marks everything as seen, e.g. when the activity list is opened.
  void markNotificationsRead() {
    if (unreadCount == 0) return;
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(read: true);
    }
    notifyListeners();
    _sync('notifications-read', remote.markNotificationsRead);
  }

  // Map ──────────────────────────────────────────────────────────────────

  /// Opens the map on a story's pin or a plan's route.
  void showOnMap(String id) {
    tab.value = 1;
    mapFocus.value = id;
  }

  /// Opens the map to pin where a new story happened, right on it.
  void pinOnMap() {
    tab.value = 1;
    pinRequested.value = true;
  }

  /// Where a new pin starts: your latest story's place, or Manila.
  LatLng get home =>
      myStories.firstOrNull?.point ?? const LatLng(14.5995, 120.9842);
}
