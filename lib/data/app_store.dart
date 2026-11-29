import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../theme/odyssey_theme.dart';
import '../widgets/photo.dart';
import 'intro_prefs.dart';
import 'models.dart';
import 'sample.dart';

enum FriendStatus { none, requested, friends }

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
/// comments, saves and friends. Lives for the session only.
class AppStore extends ChangeNotifier {
  AppStore._();

  static final instance = AppStore._();

  /// The bottom-bar tab: Home, Stories, Map, Plans, Schedule.
  final tab = ValueNotifier<int>(0);

  /// Set to a story's or plan's id to ask the map to show it.
  final mapFocus = ValueNotifier<String?>(null);

  /// When reminders appear. Loaded from the phone on sign in.
  final reminders = ValueNotifier<ReminderSettings>(const ReminderSettings());

  String _userName = 'Wayfarer';

  String get userName => _userName;

  void signIn(String name) {
    _userName = name;
    tab.value = 0;
    ReminderPrefs.load().then((r) {
      reminders.value = r;
      notifyListeners();
    });
    notifyListeners();
  }

  void setReminders(ReminderSettings settings) {
    reminders.value = settings;
    ReminderPrefs.save(settings);
    notifyListeners();
  }

  Person get me => Person(
    id: 'me',
    name: _userName,
    handle: '@${_userName.toLowerCase().replaceAll(' ', '')}',
    base: 'Hà Nội, Vietnam',
    bio: 'Tracing Southeast Asia one journey at a time.',
    tint: AppColors.ink,
    style: 'Wayfarer',
    friends: friendCount,
    cover: Photos.lanHa,
  );

  Person person(String id) =>
      id == 'me' ? me : Sample.people.firstWhere((p) => p.id == id);

  String newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  DateTime get today => DateUtils.dateOnly(DateTime.now());

  // Stories ──────────────────────────────────────────────────────────────

  final List<Story> _stories = [...Sample.stories];

  Story? story(String id) => _stories.where((s) => s.id == id).firstOrNull;

  List<Story> get publishedStories =>
      _stories.where((s) => s.published).toList()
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
  }

  /// Takes a story away; returns it so it can be put back.
  Story? deleteStory(String id) {
    final i = _stories.indexWhere((s) => s.id == id);
    if (i < 0) return null;
    final removed = _stories.removeAt(i);
    notifyListeners();
    return removed;
  }

  // Plans ────────────────────────────────────────────────────────────────

  final List<TripPlan> _plans = [...Sample.plans];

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

  List<TripPlan> get postedPlans => _plans.where((p) => p.posted).toList();

  TripPlan createPlan({
    required String title,
    required DateTime start,
    required int dayCount,
    required Photo cover,
    List<String> companionIds = const [],
  }) {
    final plan = TripPlan(
      id: newId('tp'),
      authorId: 'me',
      title: title,
      summary: '',
      cover: cover,
      start: DateUtils.dateOnly(start),
      companionIds: companionIds,
      days: [for (var i = 0; i < dayCount; i++) PlanDay(id: newId('d$i'))],
    );
    _plans.add(plan);
    notifyListeners();
    return plan;
  }

  void _update(String planId, TripPlan Function(TripPlan p) change) {
    final i = _plans.indexWhere((p) => p.id == planId);
    if (i < 0 || _plans[i].posted) return; // Posted plans are settled.
    _plans[i] = change(_plans[i]);
    notifyListeners();
  }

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
        PlanDay(id: newId('d')),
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
  }

  /// Copies someone's itinerary into your plans, starting next week. Their
  /// notes and photos stay theirs.
  TripPlan copyPlan(String planId) {
    final source = plan(planId)!;
    final copy = TripPlan(
      id: newId('tp'),
      authorId: 'me',
      title: source.title,
      summary: source.summary,
      cover: source.cover,
      start: today.add(const Duration(days: 7)),
      copiedFrom: source.id,
      days: [
        for (final d in source.days)
          PlanDay(id: newId('d'), stops: [for (final s in d.stops) s]),
      ],
    );
    _plans.add(copy);
    notifyListeners();
    return copy;
  }

  TripPlan? deletePlan(String planId) {
    final i = _plans.indexWhere((p) => p.id == planId);
    if (i < 0) return null;
    final removed = _plans.removeAt(i);
    notifyListeners();
    return removed;
  }

  /// Puts a plan back as it was — after a delete, or an undo.
  void restorePlan(TripPlan plan) {
    final i = _plans.indexWhere((p) => p.id == plan.id);
    i >= 0 ? _plans[i] = plan : _plans.add(plan);
    notifyListeners();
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

  final Map<String, Reaction> _myReactions = {};
  final Map<String, List<Comment>> _comments = {
    for (final e in Sample.comments.entries) e.key: [...e.value],
  };
  final Set<String> _saved = {};

  Reaction? reactionOf(String postId) => _myReactions[postId];

  /// Sets your reaction, or clears it with null.
  void react(String postId, Reaction? reaction) {
    reaction == null
        ? _myReactions.remove(postId)
        : _myReactions[postId] = reaction;
    notifyListeners();
  }

  Map<Reaction, int> reactionCounts(String postId) =>
      _withMine(Sample.reactions[postId], _myReactions[postId]);

  int totalReactions(String postId) => _sum(reactionCounts(postId));

  static Map<Reaction, int> _withMine(Map<Reaction, int>? base, Reaction? r) {
    final counts = {...?base};
    if (r != null) counts[r] = (counts[r] ?? 0) + 1;
    return counts;
  }

  static int _sum(Map<Reaction, int> counts) =>
      counts.values.fold(0, (a, b) => a + b);

  /// Every comment on a post, replies included, oldest first.
  List<Comment> comments(String postId) => _comments[postId] ?? const [];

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
      id: newId('c'),
      authorId: 'me',
      text: text,
      at: DateTime.now(),
      parentId: parentId,
    );
    list.add(comment);
    notifyListeners();
    return comment;
  }

  final Map<String, Reaction> _myCommentReactions = {};

  Reaction? commentReactionOf(String commentId) =>
      _myCommentReactions[commentId];

  /// Sets your reaction to a comment, or clears it with null.
  void reactToComment(String commentId, Reaction? reaction) {
    reaction == null
        ? _myCommentReactions.remove(commentId)
        : _myCommentReactions[commentId] = reaction;
    notifyListeners();
  }

  Map<Reaction, int> commentReactionCounts(String commentId) => _withMine(
    Sample.commentReactions[commentId],
    _myCommentReactions[commentId],
  );

  int totalCommentReactions(String commentId) =>
      _sum(commentReactionCounts(commentId));

  bool isSaved(String postId) => _saved.contains(postId);

  void toggleSave(String postId) {
    _saved.contains(postId) ? _saved.remove(postId) : _saved.add(postId);
    notifyListeners();
  }

  // Schedule ─────────────────────────────────────────────────────────────

  final List<ScheduleItem> _schedule = [...Sample.schedule];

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

  void addScheduleItem(ScheduleItem item) {
    _schedule.add(item);
    notifyListeners();
  }

  /// Moves something to a new date and time — it didn't happen, or the
  /// plans changed.
  void moveScheduleItem(String id, DateTime start) {
    final i = _schedule.indexWhere((s) => s.id == id);
    if (i < 0) return;
    _schedule[i] = _schedule[i].copyWith(start: start);
    notifyListeners();
  }

  /// Puts a copy of something on a new date, to do it again.
  ScheduleItem repeatScheduleItem(String id, DateTime start) {
    final copy = scheduleItem(id)!.copyWith(id: newId('sc'), start: start);
    _schedule.add(copy);
    notifyListeners();
    return copy;
  }

  ScheduleItem? removeScheduleItem(String id) {
    final i = _schedule.indexWhere((s) => s.id == id);
    if (i < 0) return null;
    final removed = _schedule.removeAt(i);
    notifyListeners();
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
            body: '“${s.title}” isn\'t published yet.',
            action: 'Finish it',
            storyId: s.id,
          ),
        );
      }
    }
    return out.where((n) => !_dismissed.contains(n.id)).toList();
  }

  // Friends ──────────────────────────────────────────────────────────────

  final Map<String, FriendStatus> _friends = {
    for (final id in Sample.friendIds) id: FriendStatus.friends,
  };

  FriendStatus statusOf(String personId) =>
      _friends[personId] ?? FriendStatus.none;

  bool isFriend(String personId) => statusOf(personId) == FriendStatus.friends;

  List<Person> get friends =>
      Sample.people.where((p) => isFriend(p.id)).toList();

  int get friendCount =>
      _friends.values.where((s) => s == FriendStatus.friends).length;

  /// Sends a request; the other wayfarer accepts a moment later.
  void addFriend(String personId) {
    _friends[personId] = FriendStatus.requested;
    notifyListeners();
    Timer(const Duration(milliseconds: 1500), () {
      if (_friends[personId] == FriendStatus.requested) {
        _friends[personId] = FriendStatus.friends;
        notifyListeners();
      }
    });
  }

  void removeFriend(String personId) {
    _friends.remove(personId);
    notifyListeners();
  }

  // Map ──────────────────────────────────────────────────────────────────

  /// Opens the map on a story's pin or a plan's route.
  void showOnMap(String id) {
    tab.value = 1;
    mapFocus.value = id;
  }

  LatLng get home => const LatLng(21.0285, 105.8542);
}
