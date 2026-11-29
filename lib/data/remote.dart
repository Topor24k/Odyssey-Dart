import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/photo.dart';
import 'backend.dart';
import 'models.dart';

/// How a friendship looks from your side.
enum FriendStatus { none, requested, incoming, friends }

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
}

/// Where the app's data lives. The app uses [SupabaseRemote]; tests use
/// [OfflineRemote]. Every person id here is as the app sees it — 'me' for
/// the signed-in person.
abstract class Remote {
  Future<Snapshot> load();

  /// Travellers to discover, newest first.
  Future<List<Person>> directory();

  /// Uploads a photo; returns its public URL.
  Future<String> upload(Uint8List bytes);

  Future<void> saveProfile(Person me);
  Future<void> saveStory(Story story);
  Future<void> deleteStory(String id);
  Future<void> savePlan(TripPlan plan);
  Future<void> deletePlan(String id);
  Future<void> saveScheduleItem(ScheduleItem item);
  Future<void> deleteScheduleItem(String id);
  Future<void> setReaction(String postId, Reaction? reaction);
  Future<void> addComment(String postId, Comment comment);
  Future<void> setCommentReaction(String commentId, Reaction? reaction);
  Future<void> setSaved(String postId, bool saved);
  Future<void> requestFriend(String personId);
  Future<void> acceptFriend(String personId);
  Future<void> removeFriend(String personId);
}

/// Saves nothing and loads an empty journal. For tests, and for running
/// the UI without a connection.
class OfflineRemote implements Remote {
  OfflineRemote({this.me});

  final Person? me;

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
  Future<void> setCommentReaction(String commentId, Reaction? r) async {}
  @override
  Future<void> setSaved(String postId, bool saved) async {}
  @override
  Future<void> requestFriend(String personId) async {}
  @override
  Future<void> acceptFriend(String personId) async {}
  @override
  Future<void> removeFriend(String personId) async {}
}

/// Odyssey's data in Supabase. Row-level security decides what each
/// person can read and change; this just asks.
class SupabaseRemote implements Remote {
  SupabaseClient get _db => Backend.client;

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

  @override
  Future<String> upload(Uint8List bytes) async {
    final (type, ext) = _imageType(bytes);
    final path = '$_uid/${newUuid()}.$ext';
    final bucket = _db.storage.from(Backend.mediaBucket);
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: type, cacheControl: '31536000'),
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

  @override
  Future<void> saveStory(Story s) => _db.from('stories').upsert({
    'id': s.id,
    'author_id': _row(s.authorId),
    'collaborator_ids': s.collaboratorIds.map(_row).toList(),
    'title': s.title,
    'subtitle': s.subtitle,
    'cover': s.cover.ref,
    'blocks': [
      for (final b in s.blocks)
        switch (b) {
          TextBlock(:final text) => {'type': 'text', 'text': text},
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
  });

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
    blocks: [
      for (final b in (r['blocks'] as List? ?? const []))
        if ((b as Map)['type'] == 'image')
          ImageBlock(
            Photo.fromRef(b['photo'] as String?),
            caption: (b['caption'] as String?) ?? '',
          )
        else
          TextBlock((b['text'] as String?) ?? ''),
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

  /// The image's content type and file extension, from its first bytes.
  static (String, String) _imageType(Uint8List b) {
    if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E) {
      return ('image/png', 'png');
    }
    if (b.length > 11 &&
        b[0] == 0x52 &&
        b[1] == 0x49 &&
        b[8] == 0x57 &&
        b[9] == 0x45) {
      return ('image/webp', 'webp');
    }
    if (b.length > 11 && b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79) {
      return ('image/heic', 'heic');
    }
    return ('image/jpeg', 'jpg');
  }
}
