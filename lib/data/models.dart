import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/photo.dart';

/// A wayfarer: a friend, a collaborator, or you. Inside the app the
/// signed-in person's id is always 'me'; the data layer swaps in the real
/// account id when it talks to the server.
class Person {
  const Person({
    required this.id,
    required this.name,
    required this.handle,
    required this.base,
    required this.bio,
    required this.tint,
    required this.style,
    this.friends = 0,
    this.mutuals = 0,
    this.cover = Photos.haGiangPeak,
    this.avatar,
  });

  /// Someone whose profile hasn't loaded (or no longer exists).
  factory Person.unknown(String id) => Person(
    id: id,
    name: 'Traveller',
    handle: '',
    base: '',
    bio: '',
    tint: tintFor(id),
    style: 'Wayfarer',
  );

  final String id;
  final String name;
  final String handle;

  /// Where they're based, e.g. "Cebu City, Cebu". May be empty.
  final String base;
  final String bio;

  /// Background colour of their initials avatar.
  final Color tint;

  /// How they travel, e.g. "Highland rider".
  final String style;
  final int friends;
  final int mutuals;

  /// The photo across the top of their profile.
  final Photo cover;

  /// Their profile picture; initials on [tint] when there's none.
  final Photo? avatar;

  String get firstName => name.split(' ').first;

  String get initials {
    final parts = name.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// A steady colour for someone's initials, picked from their id.
  static Color tintFor(String id) {
    const tints = [
      Color(0xFF4F6B5A),
      Color(0xFF5B5F7A),
      Color(0xFF8A5A44),
      Color(0xFF6E5A7E),
      Color(0xFF3F6E73),
      Color(0xFF7A6A3C),
      Color(0xFF7A4E5C),
      Color(0xFF4E6A86),
    ];
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return tints[h % tints.length];
  }

  Person copyWith({
    String? name,
    String? base,
    String? bio,
    String? style,
    int? friends,
    Photo? cover,
    Photo? avatar,
    bool clearAvatar = false,
  }) {
    final n = name ?? this.name;
    return Person(
      id: id,
      name: n,
      handle: name == null ? handle : handleFor(n),
      base: base ?? this.base,
      bio: bio ?? this.bio,
      tint: tint,
      style: style ?? this.style,
      friends: friends ?? this.friends,
      mutuals: mutuals,
      cover: cover ?? this.cover,
      avatar: clearAvatar ? null : (avatar ?? this.avatar),
    );
  }

  static String handleFor(String name) =>
      '@${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';
}

/// Anything that can be posted to the feed: a story or a travelled plan.
abstract interface class Shareable {
  String get id;
  String get authorId;

  /// When it went up, for ordering the feed.
  DateTime get postedAt;
}

// Stories ────────────────────────────────────────────────────────────────

/// One piece of a story's body: a paragraph or a photo.
sealed class Block {
  const Block();
}

/// How a paragraph lines up across the page.
enum ParagraphAlign { left, center, right, justify }

/// A paragraph, or a run of paragraphs that line up the same way.
/// `**bold**` and `*italic*` mark emphasis.
class TextBlock extends Block {
  const TextBlock(this.text, {this.align = ParagraphAlign.left});

  final String text;
  final ParagraphAlign align;
}

/// [blocks] with neighbouring paragraphs that line up the same way joined
/// into one block, so a story is saved as few pieces as it needs.
List<Block> joinParagraphs(List<Block> blocks) {
  final out = <Block>[];
  for (final b in blocks) {
    final last = out.isEmpty ? null : out.last;
    if (b is TextBlock && last is TextBlock && last.align == b.align) {
      out[out.length - 1] = TextBlock(
        '${last.text}\n\n${b.text}',
        align: b.align,
      );
    } else {
      out.add(b);
    }
  }
  return out;
}

/// What a post is about, so readers can tell what's in it at a glance.
/// [id] is how it's saved.
enum PostCategory {
  beach('beach', 'Beach'),
  islands('island_hopping', 'Island hopping'),
  mountains('mountains', 'Mountains & hiking'),
  nature('nature', 'Nature & waterfalls'),
  diving('diving', 'Diving & snorkelling'),
  food('food', 'Food & cafés'),
  culture('culture', 'Culture & history'),
  city('city', 'City'),
  festival('festival', 'Festivals'),
  roadTrip('road_trip', 'Road trip'),
  stay('stay', 'Stays'),
  adventure('adventure', 'Adventure');

  const PostCategory(this.id, this.label);

  final String id;
  final String label;

  /// How many a post can have.
  static const most = 3;

  static PostCategory? fromId(String id) {
    for (final c in values) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// A photo placed between paragraphs, with an optional caption.
class ImageBlock extends Block {
  const ImageBlock(this.photo, {this.caption = ''});

  final Photo photo;
  final String caption;
}

/// A travel story, written like an article and pinned where it happened.
class Story implements Shareable {
  const Story({
    required this.id,
    required this.authorId,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.blocks,
    required this.place,
    required this.point,
    required this.createdAt,
    this.collaboratorIds = const [],
    this.categories = const [],
    this.published = true,
    DateTime? postedAt,
    // A private field can't be a named parameter.
    // ignore: prefer_initializing_formals
  }) : _postedAt = postedAt;

  @override
  final String id;
  @override
  final String authorId;

  /// Friends who wrote it with the author.
  final List<String> collaboratorIds;

  /// What it's about: beach, food, mountains… up to [PostCategory.most].
  final List<PostCategory> categories;
  final String title;

  /// The line under the title on its card.
  final String subtitle;
  final Photo cover;
  final List<Block> blocks;

  /// Where it happened, as the writer named it, and the pin.
  final String place;
  final LatLng point;
  final DateTime createdAt;

  /// False while it's a draft only the writers can see.
  final bool published;
  final DateTime? _postedAt;

  @override
  DateTime get postedAt => _postedAt ?? createdAt;

  List<String> get writerIds => [authorId, ...collaboratorIds];

  /// Every photo in it: the cover first, then those in the text.
  List<Photo> get photos => [
    cover,
    for (final b in blocks)
      if (b is ImageBlock) b.photo,
  ];

  /// The body as plain text, emphasis marks removed.
  String get plainText => [
    for (final b in blocks)
      if (b is TextBlock) b.text.replaceAll('*', ''),
  ].join('\n\n');

  int get readMinutes {
    final words = plainText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return (words.length / 200).ceil().clamp(1, 60);
  }

  Story copyWith({
    String? title,
    String? subtitle,
    Photo? cover,
    List<Block>? blocks,
    String? place,
    LatLng? point,
    List<String>? collaboratorIds,
    List<PostCategory>? categories,
    bool? published,
    DateTime? postedAt,
  }) => Story(
    id: id,
    authorId: authorId,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    cover: cover ?? this.cover,
    blocks: blocks ?? this.blocks,
    place: place ?? this.place,
    point: point ?? this.point,
    createdAt: createdAt,
    collaboratorIds: collaboratorIds ?? this.collaboratorIds,
    categories: categories ?? this.categories,
    published: published ?? this.published,
    postedAt: postedAt ?? _postedAt,
  );
}

// Plans ──────────────────────────────────────────────────────────────────

/// One place on a plan's itinerary: a pin with a time.
class Stop {
  const Stop({
    required this.id,
    required this.name,
    required this.minutes,
    required this.point,
  });

  final String id;
  final String name;

  /// Minutes after midnight.
  final int minutes;
  final LatLng point;

  TimeOfDay get time => TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  Stop copyWith({String? name, int? minutes, LatLng? point}) => Stop(
    id: id,
    name: name ?? this.name,
    minutes: minutes ?? this.minutes,
    point: point ?? this.point,
  );
}

/// A day of a plan: its stops, earliest first, and what you wrote and
/// photographed once it was done.
class PlanDay {
  const PlanDay({
    required this.id,
    this.stops = const [],
    this.note = '',
    this.photos = const [],
  });

  final String id;
  final List<Stop> stops;
  final String note;
  final List<Photo> photos;

  bool get documented => note.trim().isNotEmpty || photos.isNotEmpty;

  PlanDay copyWith({List<Stop>? stops, String? note, List<Photo>? photos}) {
    final sorted = [...(stops ?? this.stops)]
      ..sort((a, b) => a.minutes.compareTo(b.minutes));
    return PlanDay(
      id: id,
      stops: sorted,
      note: note ?? this.note,
      photos: photos ?? this.photos,
    );
  }
}

/// Where a plan stands, today.
enum PlanStage {
  upcoming('Upcoming'),
  travelling('Travelling'),
  travelled('Back home'),
  posted('Posted');

  const PlanStage(this.label);
  final String label;
}

/// A trip itinerary: days of pinned stops. It can be changed freely —
/// dates, days, stops — until it's posted.
class TripPlan implements Shareable {
  const TripPlan({
    required this.id,
    required this.authorId,
    required this.title,
    required this.summary,
    required this.cover,
    required this.start,
    required this.days,
    this.companionIds = const [],
    this.posted = false,
    DateTime? postedAt,
    this.copiedFrom,
    // A private field can't be a named parameter.
    // ignore: prefer_initializing_formals
  }) : _postedAt = postedAt;

  @override
  final String id;
  @override
  final String authorId;

  /// Friends coming along.
  final List<String> companionIds;
  final String title;
  final String summary;
  final Photo cover;

  /// The date of Day 1. Every other day follows from it.
  final DateTime start;
  final List<PlanDay> days;
  final bool posted;
  final DateTime? _postedAt;

  /// The plan this one was copied from, if any.
  final String? copiedFrom;

  @override
  DateTime get postedAt => _postedAt ?? start;

  DateTime dateOf(int dayIndex) =>
      DateUtils.dateOnly(start).add(Duration(days: dayIndex));

  DateTime get end => dateOf(days.length - 1);

  List<Stop> get stops => [for (final d in days) ...d.stops];

  /// Every photo from the days you documented.
  List<Photo> get photos => [for (final d in days) ...d.photos];

  /// A day can be written up from its own date on.
  bool canDocument(int dayIndex, DateTime today) =>
      !dateOf(dayIndex).isAfter(DateUtils.dateOnly(today));

  /// Posting waits until the last day has come.
  bool canPost(DateTime today) =>
      !posted && days.isNotEmpty && !end.isAfter(DateUtils.dateOnly(today));

  PlanStage stage(DateTime today) {
    final t = DateUtils.dateOnly(today);
    if (posted) return PlanStage.posted;
    if (t.isBefore(dateOf(0))) return PlanStage.upcoming;
    if (t.isAfter(end)) return PlanStage.travelled;
    return PlanStage.travelling;
  }

  TripPlan copyWith({
    String? title,
    String? summary,
    Photo? cover,
    DateTime? start,
    List<PlanDay>? days,
    List<String>? companionIds,
    bool? posted,
    DateTime? postedAt,
  }) => TripPlan(
    id: id,
    authorId: authorId,
    title: title ?? this.title,
    summary: summary ?? this.summary,
    cover: cover ?? this.cover,
    start: start ?? this.start,
    days: days ?? this.days,
    companionIds: companionIds ?? this.companionIds,
    posted: posted ?? this.posted,
    postedAt: postedAt ?? _postedAt,
    copiedFrom: copiedFrom,
  );
}

// Schedule ───────────────────────────────────────────────────────────────

/// Something on your calendar, alone or with friends.
class ScheduleItem {
  const ScheduleItem({
    required this.id,
    required this.title,
    required this.place,
    required this.start,
    this.length = const Duration(hours: 1),
    this.peopleIds = const [],
    this.note,
  });

  final String id;
  final String title;
  final String place;
  final DateTime start;
  final Duration length;
  final List<String> peopleIds;
  final String? note;

  DateTime get end => start.add(length);

  ScheduleItem copyWith({
    String? id,
    String? title,
    String? place,
    DateTime? start,
    List<String>? peopleIds,
  }) => ScheduleItem(
    id: id ?? this.id,
    title: title ?? this.title,
    place: place ?? this.place,
    start: start ?? this.start,
    length: length,
    peopleIds: peopleIds ?? this.peopleIds,
    note: note,
  );
}

// Interactions ───────────────────────────────────────────────────────────

/// Ways to react to a post. Each has a word as well as an icon.
enum Reaction {
  love('Love', Icons.favorite_rounded),
  inspired('Inspired', Icons.explore_rounded),
  wantToGo('Want to go', Icons.flag_rounded),
  wow('Wow', Icons.auto_awesome_rounded);

  const Reaction(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// A comment on a post. Replies point at the comment that starts their
/// thread with [parentId]; threads are one level deep.
class Comment {
  const Comment({
    required this.id,
    required this.authorId,
    required this.text,
    required this.at,
    this.parentId,
  });

  final String id;
  final String authorId;
  final String text;
  final DateTime at;
  final String? parentId;

  bool get isReply => parentId != null;
}

// Address ────────────────────────────────────────────────────────────────

/// Where you live, from the country down to the street. Only the city and
/// province ([publicLabel]) appear on your profile; the rest stays private.
@immutable
class Address {
  const Address({
    this.country = 'Philippines',
    this.region = '',
    this.province = '',
    this.city = '',
    this.barangay = '',
    this.street = '',
  });

  final String country;
  final String region;
  final String province;

  /// City or municipality.
  final String city;
  final String barangay;

  /// Street, purok, subdivision, lot and block.
  final String street;

  bool get inPhilippines => country == 'Philippines';

  bool get isEmpty =>
      region.isEmpty && province.isEmpty && city.isEmpty && street.isEmpty;

  /// What others see: "City of Lipa, Batangas".
  String get publicLabel {
    final area = province.isNotEmpty
        ? province
        : (region.startsWith('NCR') ? 'Metro Manila' : region);
    return [
      city,
      area,
      if (!inPhilippines) country,
    ].where((p) => p.isNotEmpty).join(', ');
  }

  /// Everything, for you: street to country.
  String get fullLabel => [
    street,
    if (barangay.isNotEmpty) 'Brgy. $barangay',
    city,
    province,
    if (inPhilippines && province.isEmpty) region,
    country,
  ].where((p) => p.isNotEmpty).join(', ');

  Address copyWith({
    String? country,
    String? region,
    String? province,
    String? city,
    String? barangay,
    String? street,
  }) => Address(
    country: country ?? this.country,
    region: region ?? this.region,
    province: province ?? this.province,
    city: city ?? this.city,
    barangay: barangay ?? this.barangay,
    street: street ?? this.street,
  );

  @override
  bool operator ==(Object other) =>
      other is Address &&
      other.country == country &&
      other.region == region &&
      other.province == province &&
      other.city == city &&
      other.barangay == barangay &&
      other.street == street;

  @override
  int get hashCode =>
      Object.hash(country, region, province, city, barangay, street);
}

// Notifications ──────────────────────────────────────────────────────────

/// What happened, for a notification.
enum NotificationKind {
  reaction,
  comment,
  reply,
  commentReaction,
  friendRequest,
  friendAccepted,
  coWriter,
  companion,
  scheduleInvite,
  planCopied;

  /// As stored in the database.
  String get dbName => switch (this) {
    commentReaction => 'comment_reaction',
    friendRequest => 'friend_request',
    friendAccepted => 'friend_accepted',
    coWriter => 'co_writer',
    scheduleInvite => 'schedule_invite',
    planCopied => 'plan_copied',
    _ => name,
  };

  static NotificationKind? fromDb(String value) {
    for (final k in values) {
      if (k.dbName == value) return k;
    }
    return null;
  }
}

/// Something someone did that concerns you: a reaction, a comment, a
/// friend request, being added to a story or plan.
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.actorId,
    required this.at,
    this.postId,
    this.commentId,
    this.detail = '',
    this.read = false,
  });

  final String id;
  final NotificationKind kind;

  /// Who did it.
  final String actorId;
  final DateTime at;

  /// The story or plan it's about, if any.
  final String? postId;
  final String? commentId;

  /// A reaction's name, the start of a comment, or a post's title.
  final String detail;
  final bool read;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    kind: kind,
    actorId: actorId,
    at: at,
    postId: postId,
    commentId: commentId,
    detail: detail,
    read: read ?? this.read,
  );

  /// The sentence after the person's name, e.g. "reacted Love to your story".
  String describe() {
    final quoted = detail.isEmpty ? '' : ': “$detail”';
    return switch (kind) {
      NotificationKind.reaction => 'reacted ${_reaction(detail)}to your post',
      NotificationKind.comment => 'commented on your post$quoted',
      NotificationKind.reply => 'replied to your comment$quoted',
      NotificationKind.commentReaction =>
        'reacted ${_reaction(detail)}to your comment',
      NotificationKind.friendRequest => 'sent you a friend request',
      NotificationKind.friendAccepted => 'accepted your friend request',
      NotificationKind.coWriter =>
        'added you as a co-writer${detail.isEmpty ? '' : ' on “$detail”'}',
      NotificationKind.companion =>
        'added you to a trip${detail.isEmpty ? '' : ': “$detail”'}',
      NotificationKind.scheduleInvite =>
        'invited you${detail.isEmpty ? '' : ' to “$detail”'}',
      NotificationKind.planCopied =>
        'copied your plan${detail.isEmpty ? '' : ' “$detail”'}',
    };
  }

  static String _reaction(String name) {
    for (final r in Reaction.values) {
      if (r.name == name) return '${r.label} ';
    }
    return '';
  }
}
