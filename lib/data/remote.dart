import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:odyssey_map/odyssey_map.dart' show MapCloud;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/photo.dart';
import 'backend.dart';
import 'map_cloud.dart';
import 'models.dart';
import 'photo_safety.dart';

/// How a friendship looks from your side.
enum FriendStatus { none, requested, incoming, friends }

/// What can be reported.
enum ReportTarget { story, plan, comment, person }

/// Everything the app shows, as loaded after signing in.
class Snapshot {
  const Snapshot({
    required this.me,
    this.people = const {},
    this.stories = const [],
    this.plans = const [],
    this.schedule = const [],
    this.friends = const {},
    this.reactions = const {},
    this.comments = const {},
    this.commentReactions = const {},
    this.saved = const {},
    this.blocked = const {},
    this.address = const Address(),
    this.notifications = const [],
  });

  final Person me;
  final Map<String, Person> people;
  final List<Story> stories;
  final List<TripPlan> plans;
  final List<ScheduleItem> schedule;

  /// Everyone you're connected with, by their id.
  final Map<String, FriendStatus> friends;

  /// Post id → who reacted → how.
  final Map<String, Map<String, Reaction>> reactions;
  final Map<String, List<Comment>> comments;

  /// Comment id → who reacted → how.
  final Map<String, Map<String, Reaction>> commentReactions;
  final Set<String> saved;

  /// People you've blocked.
  final Set<String> blocked;

  /// Your own address (private to you).
  final Address address;

  /// Things that happened for you, newest first.
  final List<AppNotification> notifications;
}

/// Where the app's data lives. The app uses [SupabaseRemote]; tests use
/// [OfflineRemote]. Every person id here is as the app sees it — 'me' for
/// the signed-in person.
abstract class Remote {
  Future<Snapshot> load();

  /// Where the map saves pins, photos, visited countries and trails for
  /// this account, or `null` to keep them on this device.
  MapCloud? get mapCloud;

  /// Travellers to discover, newest first.
  Future<List<Person>> directory();

  /// Uploads a photo; returns its public URL.
  Future<String> upload(Uint8List bytes);

  Future<void> saveProfile(Person me);
  Future<void> saveAddress(Address address);
  Future<void> markNotificationsRead();

  /// Profiles of people the app hasn't loaded yet.
  Future<List<Person>> people(Iterable<String> ids);

  /// Calls [onNew] for each notification as it arrives, until the returned
  /// function is called.
  void Function() watchNotifications(void Function(AppNotification) onNew);
  Future<void> saveStory(Story story);
  Future<void> deleteStory(String id);
  Future<void> savePlan(TripPlan plan);
  Future<void> deletePlan(String id);
  Future<void> saveScheduleItem(ScheduleItem item);
  Future<void> deleteScheduleItem(String id);
  Future<void> setReaction(String postId, Reaction? reaction);
  Future<void> addComment(String postId, Comment comment);
  Future<void> deleteComment(String commentId);
  Future<void> setCommentReaction(String commentId, Reaction? reaction);
  Future<void> setSaved(String postId, bool saved);
  Future<void> requestFriend(String personId);
  Future<void> acceptFriend(String personId);
  Future<void> removeFriend(String personId);
  Future<void> block(String personId);
  Future<void> unblock(String personId);
  Future<void> report(ReportTarget target, String id, String reason);

  /// Deletes the signed-in account and everything in it, photos included,
  /// then signs out.
  Future<void> deleteAccount();
}

/// Saves nothing and loads an empty journal. For tests, and for running
/// the UI without a connection.
class OfflineRemote implements Remote {
  OfflineRemote({this.me});

  final Person? me;

  @override
  MapCloud? get mapCloud => null;

  @override
  Future<Snapshot> load() async => Snapshot(
    me:
        me ??
        Person(
          id: 'me',
          name: 'Wayfarer',
          handle: '@wayfarer',
          base: '',
          bio: '',
          tint: Person.tintFor('me'),
          style: 'Wayfarer',
        ),
  );

  @override
  Future<List<Person>> directory() async => const [];

  @override
  Future<String> upload(Uint8List bytes) async =>
      'https://example.invalid/${newUuid()}.jpg';

  @override
  Future<void> saveProfile(Person me) async {}
  @override
  Future<void> saveAddress(Address address) async {}
  @override
  Future<void> markNotificationsRead() async {}
  @override
  Future<List<Person>> people(Iterable<String> ids) async => const [];
  @override
  void Function() watchNotifications(void Function(AppNotification) onNew) =>
      () {};
  @override
  Future<void> saveStory(Story story) async {}
  @override
  Future<void> deleteStory(String id) async {}
  @override
  Future<void> savePlan(TripPlan plan) async {}
  @override
  Future<void> deletePlan(String id) async {}
  @override
  Future<void> saveScheduleItem(ScheduleItem item) async {}
  @override
  Future<void> deleteScheduleItem(String id) async {}
  @override
  Future<void> setReaction(String postId, Reaction? reaction) async {}
  @override
  Future<void> addComment(String postId, Comment comment) async {}
  @override
  Future<void> deleteComment(String commentId) async {}
  @override
  Future<void> setCommentReaction(String commentId, Reaction? r) async {}
  @override
  Future<void> setSaved(String postId, bool saved) async {}
  @override
  Future<void> requestFriend(String personId) async {}
  @override
  Future<void> acceptFriend(String personId) async {}
  @override
  Future<void> removeFriend(String personId) async {}
  @override
  Future<void> block(String personId) async {}
  @override
  Future<void> unblock(String personId) async {}
  @override
  Future<void> report(ReportTarget target, String id, String reason) async {}
  @override
  Future<void> deleteAccount() async {}
}

/// Odyssey's data in Supabase. Row-level security decides what each
/// person can read and change; this just asks.
class SupabaseRemote implements Remote {
  SupabaseClient get _db => Backend.client;

  @override
  late final MapCloud mapCloud = SupabaseMapCloud(upload: upload);

  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw const AuthException('Not signed in.');
    return id;
  }

  /// The app calls the signed-in person 'me'; the database knows their id.
  String _app(String id) => id == _db.auth.currentUser?.id ? 'me' : id;
  String _row(String id) => id == 'me' ? _uid : id;

  // How many ids to put in one `in (...)` filter, to keep URLs short.
  static const _chunk = 80;
  static const _feedSize = 60;

  Future<List<Map<String, dynamic>>> _whereIn(
    String table,
    String column,
    Iterable<String> values, {
    String select = '*',
  }) async {
    final list = values.toSet().toList();
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < list.length; i += _chunk) {
      final part = list.sublist(i, (i + _chunk).clamp(0, list.length));
      out.addAll(await _db.from(table).select(select).inFilter(column, part));
    }
    return out;
  }

  @override
  Future<Snapshot> load() async {
    final uid = _uid;
    // Independent reads go together.
    final results = await Future.wait<Object?>(<Future<Object?>>[
      _db.from('profiles').select().eq('id', uid).maybeSingle(),
      _db
          .from('stories')
          .select()
          .or('author_id.eq.$uid,collaborator_ids.cs.{$uid}'),
      _db
          .from('stories')
          .select()
          .eq('published', true)
          .order('posted_at', ascending: false)
          .limit(_feedSize),
      _db
          .from('plans')
          .select()
          .or('author_id.eq.$uid,companion_ids.cs.{$uid}'),
      _db
          .from('plans')
          .select()
          .eq('posted', true)
          .order('posted_at', ascending: false)
          .limit(_feedSize),
      _db.from('schedule_items').select().order('starts_at'),
      _db.from('friendships').select(),
      _db.from('saves').select('post_id').eq('user_id', uid),
      _db.from('blocks').select('blocked_id').eq('blocker_id', uid),
    ]);

    final meRow = results[0] as Map<String, dynamic>?;
    List<Map<String, dynamic>> rows(int i) =>
        (results[i] as List).cast<Map<String, dynamic>>();

    final stories = <String, Story>{
      for (final r in [...rows(1), ...rows(2)]) r['id'] as String: _story(r),
    };
    final plans = <String, TripPlan>{
      for (final r in [...rows(3), ...rows(4)]) r['id'] as String: _plan(r),
    };
    final schedule = [for (final r in rows(5)) _scheduleItem(r)];

    final friends = <String, FriendStatus>{};
    for (final r in rows(6)) {
      final requester = r['requester_id'] as String;
      final other = requester == uid ? r['addressee_id'] as String : requester;
      friends[other] = r['status'] == 'accepted'
          ? FriendStatus.friends
          : (requester == uid ? FriendStatus.requested : FriendStatus.incoming);
    }

    var address = const Address();
    try {
      final row = await _db
          .from('addresses')
          .select()
          .eq('user_id', uid)
          .maybeSingle();
      if (row != null) address = _address(row);
    } on PostgrestException catch (e) {
      debugPrint('Addresses not set up yet: ${e.message}');
    }
    var notifications = <AppNotification>[];
    try {
      final rows = await _db
          .from('notifications')
          .select()
          .order('created_at', ascending: false)
          .limit(60);
      notifications = [for (final r in rows) ?_notification(r)];
    } on PostgrestException catch (e) {
      debugPrint('Notifications not set up yet: ${e.message}');
    }

    final postIds = [...stories.keys, ...plans.keys];
    final reactionRows = await _whereIn(
      'reactions',
      'post_id',
      postIds,
      select: 'post_id,user_id,reaction',
    );
    final commentRows = await _whereIn('comments', 'post_id', postIds);
    final commentReactionRows = await _whereIn(
      'comment_reactions',
      'comment_id',
      commentRows.map((c) => c['id'] as String),
      select: 'comment_id,user_id,reaction',
    );

    final reactions = <String, Map<String, Reaction>>{};
    for (final r in reactionRows) {
      final reaction = _reaction(r['reaction']);
      if (reaction == null) continue;
      (reactions[r['post_id'] as String] ??= {})[_app(r['user_id'])] = reaction;
    }
    final comments = <String, List<Comment>>{};
    for (final r in commentRows) {
      (comments[r['post_id'] as String] ??= []).add(_comment(r));
    }
    for (final list in comments.values) {
      list.sort((a, b) => a.at.compareTo(b.at));
    }
    final commentReactions = <String, Map<String, Reaction>>{};
    for (final r in commentReactionRows) {
      final reaction = _reaction(r['reaction']);
      if (reaction == null) continue;
      (commentReactions[r['comment_id'] as String] ??= {})[_app(r['user_id'])] =
          reaction;
    }

    // Everyone the journal mentions.
    final ids = <String>{
      for (final s in stories.values) ...s.writerIds,
      for (final p in plans.values) ...[p.authorId, ...p.companionIds],
      for (final s in schedule) ...s.peopleIds,
      ...friends.keys,
      for (final list in comments.values) ...list.map((c) => c.authorId),
      for (final n in notifications) n.actorId,
    }..remove('me');
    final people = {
      for (final r in await _whereIn('profiles', 'id', ids.map(_row)))
        _app(r['id']): _person(r),
    };

    return Snapshot(
      me: meRow == null ? _blankMe() : _person(meRow),
      people: people,
      stories: stories.values.toList(),
      plans: plans.values.toList(),
      schedule: schedule,
      friends: {for (final e in friends.entries) _app(e.key): e.value},
      reactions: reactions,
      comments: comments,
      commentReactions: commentReactions,
      saved: {for (final r in rows(7)) r['post_id'] as String},
      blocked: {for (final r in rows(8)) _app(r['blocked_id'] as String)},
      address: address,
      notifications: notifications,
    );
  }

  Person _blankMe() {
    final email = _db.auth.currentUser?.email ?? '';
    final name =
        (_db.auth.currentUser?.userMetadata?['name'] as String?) ??
        email.split('@').first;
    return Person(
      id: 'me',
      name: name,
      handle: Person.handleFor(name),
      base: '',
      bio: '',
      tint: Person.tintFor(_uid),
      style: 'Wayfarer',
      cover: Photos.coverFor(_uid),
    );
  }

  @override
  Future<List<Person>> directory() async {
    final rows = await _db
        .from('profiles')
        .select()
        .neq('id', _uid)
        .order('created_at', ascending: false)
        .limit(200);
    return [for (final r in rows) _person(r)];
  }

  /// Every photo is re-saved without its hidden details (where it was
  /// taken, when, which phone) before it leaves the phone.
  @override
  Future<String> upload(Uint8List bytes) async {
    final clean = await cleanPhoto(bytes);
    final path = '$_uid/${newUuid()}.jpg';
    final bucket = _db.storage.from(Backend.mediaBucket);
    await bucket.uploadBinary(
      path,
      clean,
      fileOptions: const FileOptions(
        contentType: 'image/jpeg',
        cacheControl: '31536000',
      ),
    );
    return bucket.getPublicUrl(path);
  }

  @override
  Future<void> saveProfile(Person me) => _db
      .from('profiles')
      .update({
        'name': me.name,
        'location': me.base,
        'bio': me.bio,
        'style': me.style,
        'avatar_url': me.avatar?.ref,
        'cover_url': me.cover.ref,
      })
      .eq('id', _uid);

  /// The author saves the whole story; a co-writer can only update it (row
  /// security lets only the author create it).
  @override
  Future<void> saveAddress(Address a) => _db.from('addresses').upsert({
    'user_id': _uid,
    'country': a.country,
    'region': a.region,
    'province': a.province,
    'city': a.city,
    'barangay': a.barangay,
    'street': a.street,
  });

  @override
  Future<void> markNotificationsRead() => _db
      .from('notifications')
      .update({'read': true})
      .eq('user_id', _uid)
      .eq('read', false);

  @override
  Future<List<Person>> people(Iterable<String> ids) async => [
    for (final r in await _whereIn('profiles', 'id', ids.map(_row))) _person(r),
  ];

  @override
  void Function() watchNotifications(void Function(AppNotification) onNew) {
    final channel = _db
        .channel('notifications-$_uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: _uid,
          ),
          callback: (payload) {
            final n = _notification(payload.newRecord);
            if (n != null) onNew(n);
          },
        )
        .subscribe();
    return () => _db.removeChannel(channel);
  }

  @override
  Future<void> saveStory(Story s) async {
    final row = _storyRow(s);
    try {
      await _writeStory(s, row);
    } on PostgrestException catch (e) {
      // Until the categories migration has run there's no such column:
      // save everything else rather than nothing.
      if (e.code != 'PGRST204' || !row.containsKey('categories')) rethrow;
      debugPrint('Stories have no categories column yet; saved without.');
      row.remove('categories');
      await _writeStory(s, row);
    }
  }

  Future<void> _writeStory(Story s, Map<String, dynamic> row) async {
    if (s.authorId == 'me') {
      await _db.from('stories').upsert(row);
      return;
    }
    row
      ..remove('author_id')
      ..remove('created_at');
    await _db.from('stories').update(row).eq('id', s.id);
  }

  Map<String, dynamic> _storyRow(Story s) => {
    'id': s.id,
    'author_id': _row(s.authorId),
    'collaborator_ids': s.collaboratorIds.map(_row).toList(),
    'title': s.title,
    'subtitle': s.subtitle,
    'cover': s.cover.ref,
    'categories': [for (final c in s.categories) c.id],
    'blocks': [
      for (final b in s.blocks)
        switch (b) {
          TextBlock(:final text, :final align) => {
            'type': 'text',
            'text': text,
            if (align != ParagraphAlign.left) 'align': align.name,
          },
          ImageBlock(:final photo, :final caption) => {
            'type': 'image',
            'photo': photo.ref,
            'caption': caption,
          },
        },
    ],
    'place': s.place,
    'lat': s.point.latitude,
    'lng': s.point.longitude,
    'published': s.published,
    'posted_at': s.published ? s.postedAt.toUtc().toIso8601String() : null,
    'created_at': s.createdAt.toUtc().toIso8601String(),
  };

  @override
  Future<void> deleteStory(String id) =>
      _db.from('stories').delete().eq('id', id);

  @override
  Future<void> savePlan(TripPlan p) => _db.from('plans').upsert({
    'id': p.id,
    'author_id': _row(p.authorId),
    'companion_ids': p.companionIds.map(_row).toList(),
    'title': p.title,
    'summary': p.summary,
    'cover': p.cover.ref,
    'start_date': _date(p.start),
    'days': [
      for (final d in p.days)
        {
          'id': d.id,
          'note': d.note,
          'photos': [for (final ph in d.photos) ph.ref],
          'stops': [
            for (final s in d.stops)
              {
                'id': s.id,
                'name': s.name,
                'minutes': s.minutes,
                'lat': s.point.latitude,
                'lng': s.point.longitude,
              },
          ],
        },
    ],
    'posted': p.posted,
    'posted_at': p.posted ? p.postedAt.toUtc().toIso8601String() : null,
    'copied_from': p.copiedFrom,
  });

  @override
  Future<void> deletePlan(String id) => _db.from('plans').delete().eq('id', id);

  @override
  Future<void> saveScheduleItem(ScheduleItem i) =>
      _db.from('schedule_items').upsert({
        'id': i.id,
        'owner_id': _uid,
        'title': i.title,
        'place': i.place,
        'starts_at': i.start.toUtc().toIso8601String(),
        'length_minutes': i.length.inMinutes.clamp(1, 60 * 24 * 30),
        'people_ids': i.peopleIds.map(_row).toList(),
        'note': i.note,
      });

  @override
  Future<void> deleteScheduleItem(String id) =>
      _db.from('schedule_items').delete().eq('id', id);

  @override
  Future<void> setReaction(String postId, Reaction? reaction) =>
      reaction == null
      ? _db.from('reactions').delete().eq('post_id', postId).eq('user_id', _uid)
      : _db.from('reactions').upsert({
          'post_id': postId,
          'user_id': _uid,
          'reaction': reaction.name,
        });

  @override
  Future<void> addComment(String postId, Comment c) =>
      _db.from('comments').insert({
        'id': c.id,
        'post_id': postId,
        'author_id': _uid,
        'parent_id': c.parentId,
        'text': c.text,
        'created_at': c.at.toUtc().toIso8601String(),
      });

  @override
  Future<void> deleteComment(String commentId) =>
      _db.from('comments').delete().eq('id', commentId);

  @override
  Future<void> setCommentReaction(String commentId, Reaction? reaction) =>
      reaction == null
      ? _db
            .from('comment_reactions')
            .delete()
            .eq('comment_id', commentId)
            .eq('user_id', _uid)
      : _db.from('comment_reactions').upsert({
          'comment_id': commentId,
          'user_id': _uid,
          'reaction': reaction.name,
        });

  @override
  Future<void> setSaved(String postId, bool saved) => saved
      ? _db.from('saves').upsert({'user_id': _uid, 'post_id': postId})
      : _db.from('saves').delete().eq('user_id', _uid).eq('post_id', postId);

  @override
  Future<void> requestFriend(String personId) => _db.from('friendships').insert(
    {'requester_id': _uid, 'addressee_id': _row(personId)},
  );

  @override
  Future<void> acceptFriend(String personId) => _db
      .from('friendships')
      .update({'status': 'accepted'})
      .eq('requester_id', _row(personId))
      .eq('addressee_id', _uid);

  @override
  Future<void> removeFriend(String personId) {
    final me = _uid;
    final them = _row(personId);
    return _db
        .from('friendships')
        .delete()
        .or(
          'and(requester_id.eq.$me,addressee_id.eq.$them),'
          'and(requester_id.eq.$them,addressee_id.eq.$me)',
        );
  }

  @override
  Future<void> block(String personId) async {
    await _db.from('blocks').upsert({
      'blocker_id': _uid,
      'blocked_id': _row(personId),
    });
    await removeFriend(personId);
  }

  @override
  Future<void> unblock(String personId) => _db
      .from('blocks')
      .delete()
      .eq('blocker_id', _uid)
      .eq('blocked_id', _row(personId));

  @override
  Future<void> report(ReportTarget target, String id, String reason) =>
      _db.from('reports').insert({
        'reporter_id': _uid,
        'target_type': target.name,
        'target_id': _row(id),
        'reason': reason,
      });

  @override
  Future<void> deleteAccount() async {
    // Photos first: storage files can only be removed through Storage.
    final bucket = _db.storage.from(Backend.mediaBucket);
    final folder = _uid;
    while (true) {
      final files = await bucket.list(
        path: folder,
        searchOptions: const SearchOptions(limit: 100),
      );
      if (files.isEmpty) break;
      await bucket.remove([for (final f in files) '$folder/${f.name}']);
      if (files.length < 100) break;
    }
    await _db.rpc('delete_my_account');
    await AuthService.signOut();
  }

  // Rows → the app's models ──────────────────────────────────────────────

  Person _person(Map<String, dynamic> r) {
    final id = r['id'] as String;
    final name = ((r['name'] as String?) ?? '').trim();
    final shown = name.isEmpty ? 'Traveller' : name;
    final avatar = r['avatar_url'] as String?;
    return Person(
      id: _app(id),
      name: shown,
      handle: Person.handleFor(shown),
      base: (r['location'] as String?) ?? '',
      bio: (r['bio'] as String?) ?? '',
      tint: Person.tintFor(id),
      style: ((r['style'] as String?) ?? '').isEmpty
          ? 'Wayfarer'
          : r['style'] as String,
      cover: Photo.fromRef(
        r['cover_url'] as String?,
        fallback: Photos.coverFor(id),
      ),
      avatar: avatar == null || avatar.isEmpty ? null : Photo.network(avatar),
    );
  }

  Address _address(Map<String, dynamic> r) => Address(
    country: (r['country'] as String?) ?? 'Philippines',
    region: (r['region'] as String?) ?? '',
    province: (r['province'] as String?) ?? '',
    city: (r['city'] as String?) ?? '',
    barangay: (r['barangay'] as String?) ?? '',
    street: (r['street'] as String?) ?? '',
  );

  AppNotification? _notification(Map<String, dynamic> r) {
    final kind = NotificationKind.fromDb((r['kind'] as String?) ?? '');
    final actor = r['actor_id'] as String?;
    if (kind == null || actor == null) return null;
    return AppNotification(
      id: r['id'] as String,
      kind: kind,
      actorId: _app(actor),
      at: _time(r['created_at']) ?? DateTime.now(),
      postId: r['post_id'] as String?,
      commentId: r['comment_id'] as String?,
      detail: (r['detail'] as String?) ?? '',
      read: r['read'] as bool? ?? false,
    );
  }

  Story _story(Map<String, dynamic> r) => Story(
    id: r['id'] as String,
    authorId: _app(r['author_id'] as String),
    collaboratorIds: [
      for (final id in (r['collaborator_ids'] as List? ?? const []))
        _app(id as String),
    ],
    title: (r['title'] as String?) ?? '',
    subtitle: (r['subtitle'] as String?) ?? '',
    cover: Photo.fromRef(r['cover'] as String?),
    categories: [
      for (final id in (r['categories'] as List? ?? const []))
        ?PostCategory.fromId(id as String),
    ],
    blocks: [
      for (final b in (r['blocks'] as List? ?? const []))
        if ((b as Map)['type'] == 'image')
          ImageBlock(
            Photo.fromRef(b['photo'] as String?),
            caption: (b['caption'] as String?) ?? '',
          )
        else
          TextBlock(
            (b['text'] as String?) ?? '',
            align:
                ParagraphAlign.values.asNameMap()[b['align']] ??
                ParagraphAlign.left,
          ),
    ],
    place: (r['place'] as String?) ?? '',
    point: LatLng((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble()),
    createdAt: _time(r['created_at']) ?? DateTime.now(),
    published: r['published'] as bool? ?? false,
    postedAt: _time(r['posted_at']),
  );

  TripPlan _plan(Map<String, dynamic> r) => TripPlan(
    id: r['id'] as String,
    authorId: _app(r['author_id'] as String),
    companionIds: [
      for (final id in (r['companion_ids'] as List? ?? const []))
        _app(id as String),
    ],
    title: (r['title'] as String?) ?? '',
    summary: (r['summary'] as String?) ?? '',
    cover: Photo.fromRef(r['cover'] as String?),
    start: DateTime.parse(r['start_date'] as String),
    days: [
      for (final d in (r['days'] as List? ?? const []))
        PlanDay(
          id: (d as Map)['id'] as String? ?? newUuid(),
          note: (d['note'] as String?) ?? '',
          photos: [
            for (final p in (d['photos'] as List? ?? const []))
              Photo.fromRef(p as String?),
          ],
          stops: [
            for (final s in (d['stops'] as List? ?? const []))
              Stop(
                id: (s as Map)['id'] as String? ?? newUuid(),
                name: (s['name'] as String?) ?? '',
                minutes: (s['minutes'] as num?)?.toInt() ?? 0,
                point: LatLng(
                  (s['lat'] as num).toDouble(),
                  (s['lng'] as num).toDouble(),
                ),
              ),
          ]..sort((a, b) => a.minutes.compareTo(b.minutes)),
        ),
    ],
    posted: r['posted'] as bool? ?? false,
    postedAt: _time(r['posted_at']),
    copiedFrom: r['copied_from'] as String?,
  );

  ScheduleItem _scheduleItem(Map<String, dynamic> r) => ScheduleItem(
    id: r['id'] as String,
    title: (r['title'] as String?) ?? '',
    place: (r['place'] as String?) ?? '',
    start: _time(r['starts_at']) ?? DateTime.now(),
    length: Duration(minutes: (r['length_minutes'] as num?)?.toInt() ?? 60),
    peopleIds: [
      for (final id in (r['people_ids'] as List? ?? const []))
        _app(id as String),
    ],
    note: r['note'] as String?,
  );

  Comment _comment(Map<String, dynamic> r) => Comment(
    id: r['id'] as String,
    authorId: _app(r['author_id'] as String),
    text: (r['text'] as String?) ?? '',
    at: _time(r['created_at']) ?? DateTime.now(),
    parentId: r['parent_id'] as String?,
  );

  static Reaction? _reaction(Object? name) {
    for (final r in Reaction.values) {
      if (r.name == name) return r;
    }
    return null;
  }

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
