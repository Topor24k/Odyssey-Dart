import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show Epsg3857;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:odyssey_map/odyssey_map.dart'
    show GalleryPhoto, MapPin, MapTrail;
import 'package:odyssey/auth/validators.dart';
import 'package:odyssey/data/app_store.dart';
import 'package:odyssey/data/intro_prefs.dart';
import 'package:odyssey/data/map_cloud.dart';
import 'package:odyssey/data/models.dart';
import 'package:odyssey/data/ph_places.dart';
import 'package:odyssey/data/photo_safety.dart';
import 'package:odyssey/data/place_search.dart';
import 'package:odyssey/data/remote.dart';
import 'package:odyssey/theme/odyssey_theme.dart';
import 'package:odyssey/widgets/kit.dart';
import 'package:odyssey/widgets/logo.dart';
import 'package:odyssey/widgets/map_bits.dart';
import 'package:odyssey/widgets/photo.dart';
import 'package:odyssey/widgets/rich_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  // Tests never reach Supabase.
  AppStore.instance.remote = OfflineRemote();

  placeSearchTests();
  writingAndMapTests();

  group('Email', () {
    test('accepts well-formed addresses', () {
      expect(validateEmail('kayeen@example.com'), isNull);
      expect(validateEmail('  mai.thao+trips@mail.co.vn '), isNull);
    });

    test('rejects empty or malformed addresses', () {
      expect(validateEmail(''), isNotNull);
      expect(validateEmail(null), isNotNull);
      expect(validateEmail('kayeen'), isNotNull);
      expect(validateEmail('kayeen@example'), isNotNull);
      expect(validateEmail('kay een@example.com'), isNotNull);
    });
  });

  group('Passwords', () {
    test('new passwords need eight characters', () {
      expect(validateNewPassword('short'), isNotNull);
      expect(validateNewPassword('longenough'), isNull);
    });
  });

  group('Names', () {
    test('a name is required', () {
      expect(validateName('  '), isNotNull);
      expect(validateName('Kayeen'), isNull);
    });

    test('display name comes from the email', () {
      expect(nameFromEmail('kayeen.campana@example.com'), 'Kayeen');
      expect(nameFromEmail('MAI_thao@x.vn'), 'Mai');
      expect(nameFromEmail('@x.com'), 'Wayfarer');
    });

    test('an empty log-in signs in as Wayfarer', () {
      expect(nameFromEmail(''), 'Wayfarer');
    });
  });

  group('Photos', () {
    test('every bundled cover has a file and a credit', () {
      final credits = File('assets/photos/CREDITS.md').readAsStringSync();
      for (final photo in Photos.covers) {
        expect(
          File('assets/photos/${photo.name}.jpg').existsSync(),
          isTrue,
          reason: photo.name,
        );
        expect(credits, contains('`${photo.name}.jpg`'));
      }
    });

    test('saved references come back as the same photo', () {
      expect(Photo.fromRef(Photos.lanHa.ref), Photos.lanHa);
      const url = 'https://example.com/a.jpg';
      expect(Photo.fromRef(url), const Photo.network(url));
      expect(Photo.fromRef(null, fallback: Photos.trangAn), Photos.trangAn);
      expect(
        () => Photo.picked(Uint8List.fromList([1, 2, 3])).ref,
        throwsStateError,
      );
    });
  });

  group('People', () {
    test('handles, initials and tints are steady', () {
      expect(Person.handleFor('Mai Thảo Nguyễn'), '@maithonguyn');
      expect(Person.unknown('x').initials, 'T');
      expect(Person.tintFor('abc'), Person.tintFor('abc'));
      final p = Person.unknown('x').copyWith(name: 'Kay Een');
      expect(p.initials, 'KE');
      expect(p.handle, '@kayeen');
    });
  });

  group('Saving', () {
    final store = AppStore.instance;
    late RecordingRemote remote;

    setUp(() async {
      remote = RecordingRemote();
      store.remote = remote;
      await store.load();
    });

    test('quick changes are saved once, as the latest version', () async {
      final p = store.createPlan(
        title: 'Batch',
        start: DateTime.now().add(const Duration(days: 9)),
        dayCount: 3,
        cover: Photos.lanHa,
      );
      store.addDay(p.id);
      store.addDay(p.id);
      await store.flush();
      final writes = remote.plans.where((x) => x.id == p.id).toList();
      expect(writes, hasLength(1));
      expect(writes.single.days, hasLength(5));
    });

    test('photos from the phone upload before the story, only once', () async {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      store.saveStory(
        draft(store, 's-up').copyWith(cover: Photo.picked(bytes)),
      );
      await store.flush();
      expect(remote.uploads, 1);
      expect(remote.stories.last.cover.url, isNotNull);
      expect(store.story('s-up')!.cover.url, isNotNull);

      store.saveStory(store.story('s-up')!.copyWith(title: 'Again'));
      await store.flush();
      expect(remote.uploads, 1);
      expect(remote.stories.last.title, 'Again');
    });

    test('a delete reaches the server, and undo saves it again', () async {
      store.saveStory(draft(store, 's-gone'));
      await store.flush();
      store.deleteStory('s-gone');
      await store.flush();
      expect(remote.deleted, contains('s-gone'));
      final p = store.createPlan(
        title: 'Undo',
        start: DateTime.now(),
        dayCount: 1,
        cover: Photos.lanHa,
      );
      final removed = store.deletePlan(p.id)!;
      store.restorePlan(removed);
      await store.flush();
      expect(remote.deleted, isNot(contains(p.id)));
      expect(remote.plans.last.id, p.id);
    });

    test('a failed save says so, and keeps the change here', () async {
      store.remote = FailingRemote();
      final p = store.createPlan(
        title: 'Offline',
        start: DateTime.now(),
        dayCount: 1,
        cover: Photos.lanHa,
      );
      await store.flush();
      expect(store.problem.value, isNotNull);
      expect(store.plan(p.id), isNotNull);
      store.problem.value = null;
    });

    test('signing out forgets everything', () async {
      store.saveStory(draft(store, 's-mine'));
      store.reset();
      expect(store.story('s-mine'), isNull);
      expect(store.loaded, isFalse);
      await store.load();
      expect(store.loaded, isTrue);
    });
  });

  group('Stories', () {
    final store = AppStore.instance;

    setUp(() async {
      store.remote = RecordingRemote();
      await store.load();
    });

    test('a draft stays off the feed until it is published', () {
      store.saveStory(draft(store, 's-test'));
      expect(store.myStories.map((s) => s.id), contains('s-test'));
      expect(store.feed.map((p) => p.id), isNot(contains('s-test')));

      store.saveStory(
        store
            .story('s-test')!
            .copyWith(published: true, postedAt: DateTime.now()),
      );
      expect(store.feed.first.id, 's-test');
      expect(store.publishedStories.map((s) => s.id), contains('s-test'));
    });

    test('photos sit where they were placed, after the cover', () {
      final s = draft(store, 's-photos');
      expect(s.photos, [Photos.lanHa, Photos.trangAn]);
      expect(s.plainText, 'Hello road.\n\nMore words.');
    });

    test('a deleted story can be put back', () {
      store.saveStory(draft(store, 's-delete'));
      final removed = store.deleteStory('s-delete');
      expect(store.story('s-delete'), isNull);
      store.saveStory(removed!);
      expect(store.story('s-delete'), isNotNull);
    });

    test('a collaborator sees the story among their own', () {
      store.saveStory(
        Story(
          id: 's-cowritten',
          authorId: 'p-hana',
          collaboratorIds: const ['me'],
          title: 'Together',
          subtitle: '',
          cover: Photos.hoiAnLanterns,
          blocks: const [],
          place: 'Hội An',
          point: store.home,
          createdAt: DateTime.now(),
        ),
      );
      expect(store.myStories.map((s) => s.id), contains('s-cowritten'));
    });
  });

  group('Bold and italic', () {
    test('reading hides the marks and keeps the style', () {
      const base = TextStyle();
      final spans = emphasisSpans('A **big** and *soft* day', base);
      final texts = [for (final s in spans) (s as TextSpan).text];
      expect(texts, ['A ', 'big', ' and ', 'soft', ' day']);
      expect((spans[1] as TextSpan).style!.fontWeight, FontWeight.w700);
      expect((spans[3] as TextSpan).style!.fontStyle, FontStyle.italic);
    });

    test('the toolbar wraps and unwraps a selection', () {
      final c = EmphasisController(text: 'It never cleared.');
      c.selection = const TextSelection(baseOffset: 3, extentOffset: 8);
      c.toggle('**');
      expect(c.text, 'It **never** cleared.');
      c.toggle('**');
      expect(c.text, 'It never cleared.');
      c.selection = const TextSelection.collapsed(offset: 0);
      c.toggle('*');
      expect(c.text, '**It never cleared.');
      expect(c.selection.baseOffset, 1);
    });
  });

  group('Plans', () {
    final store = AppStore.instance;

    setUp(() async {
      store.remote = RecordingRemote();
      await store.load();
    });

    TripPlan fresh() => store.createPlan(
      title: 'Test trip',
      start: DateTime.now().add(const Duration(days: 30)),
      dayCount: 3,
      cover: Photos.lanHa,
    );

    Stop stop(String id, int minutes) =>
        Stop(id: id, name: id, minutes: minutes, point: store.home);

    test('moving the start moves every day with it', () {
      final p = fresh();
      final later = p.start.add(const Duration(days: 5));
      store.movePlanStart(p.id, later);
      final moved = store.plan(p.id)!;
      expect(moved.dateOf(0), later);
      expect(moved.dateOf(2), later.add(const Duration(days: 2)));
    });

    test('moving a day renumbers it and gives it the new date', () {
      final p = fresh();
      store.addStop(p.id, 2, stop('last-day-stop', 600));
      store.moveDay(p.id, 2, 0);
      final moved = store.plan(p.id)!;
      expect(moved.days.first.stops.single.id, 'last-day-stop');
      expect(moved.dateOf(0), p.start);
    });

    test('stops keep time order and can move between days', () {
      final p = fresh();
      store.addStop(p.id, 0, stop('b', 14 * 60));
      store.addStop(p.id, 0, stop('a', 8 * 60));
      expect(store.plan(p.id)!.days[0].stops.map((s) => s.id), ['a', 'b']);
      store.saveStop(p.id, 1, stop('b', 9 * 60));
      final moved = store.plan(p.id)!;
      expect(moved.days[0].stops.map((s) => s.id), ['a']);
      expect(moved.days[1].stops.map((s) => s.id), ['b']);
      store.removeStop(p.id, 'a');
      expect(store.plan(p.id)!.days[0].stops, isEmpty);
    });

    test('days are written up from their date, posted after the last', () {
      final now = DateTime.now();
      final away = trip(store, 'tp-away', startOffset: -1); // Day 2 today.
      expect(away.canDocument(0, now), isTrue);
      expect(away.canDocument(1, now), isTrue);
      expect(away.canPost(now), isTrue);
      final soon = trip(store, 'tp-soon', startOffset: 2);
      expect(soon.canDocument(0, now), isFalse);
      expect(soon.canPost(now), isFalse);
      expect(soon.stage(now), PlanStage.upcoming);
    });

    test('a posted plan is on the feed and can no longer change', () {
      final p = trip(store, 'tp-back', startOffset: -4);
      store.documentDay(p.id, 1, note: 'Bikes in Tam Cốc.', photos: const []);
      store.postPlan(p.id);
      final posted = store.plan(p.id)!;
      expect(posted.posted, isTrue);
      expect(store.feed.first.id, p.id);
      store.editPlan(p.id, title: 'Changed');
      expect(store.plan(p.id)!.title, 'tp-back');
    });

    test('copying a plan takes the route, not the photos or notes', () {
      final source = trip(
        store,
        'tp-theirs',
        startOffset: -20,
        author: 'p-niran',
        posted: true,
      );
      final copy = store.copyPlan(source.id);
      expect(copy.authorId, 'me');
      expect(copy.copiedFrom, source.id);
      expect(copy.posted, isFalse);
      expect(copy.stops.length, source.stops.length);
      expect(copy.photos, isEmpty);
      expect(copy.days.every((d) => d.note.isEmpty), isTrue);
      expect(copy.start.isAfter(DateTime.now()), isTrue);
    });

    test('plan days show on their dates', () {
      final p = trip(store, 'tp-dates', startOffset: 3);
      final days = store.planDaysOn(p.dateOf(1));
      expect(days.any((d) => d.$1.id == p.id && d.$2 == 1), isTrue);
    });
  });

  group('Schedule', () {
    final store = AppStore.instance;

    setUp(() async {
      store.remote = RecordingRemote();
      await store.load();
      final today = store.today;
      store
        ..addScheduleItem(
          ScheduleItem(
            id: 'sc-past',
            title: 'Duong Lam village',
            place: 'Sơn Tây',
            start: today.subtract(const Duration(days: 3)),
          ),
        )
        ..addScheduleItem(
          ScheduleItem(
            id: 'sc-cooking',
            title: 'Cooking class',
            place: 'Hội An',
            start: today.subtract(const Duration(days: 9)),
            peopleIds: const ['p-hana'],
          ),
        )
        ..addScheduleItem(
          ScheduleItem(
            id: 'sc-soon',
            title: 'West Lake ride',
            place: 'Hà Nội',
            start: today.add(const Duration(hours: 20)),
          ),
        );
    });

    test('upcoming starts today; the past is in the archive', () {
      final today = store.today;
      expect(store.upcoming.map((s) => s.id), ['sc-soon']);
      expect(store.archive().every((s) => s.start.isBefore(today)), isTrue);
      expect(store.archive().map((s) => s.id), ['sc-past', 'sc-cooking']);
    });

    test('the archive can be searched by place or friend', () {
      expect(store.archive('sơn tây').map((s) => s.id), ['sc-past']);
      expect(store.archive('hana').map((s) => s.id), ['sc-cooking']);
      expect(store.archive('nowhere at all'), isEmpty);
    });

    test('something that did not happen can be moved, or done again', () {
      final when = store.today.add(const Duration(days: 2, hours: 9));
      store.moveScheduleItem('sc-past', when);
      expect(store.upcoming.map((s) => s.id), contains('sc-past'));

      final again = store.repeatScheduleItem('sc-cooking', when);
      expect(store.scheduleItem('sc-cooking'), isNotNull);
      expect(store.scheduleItem(again.id)!.start, when);
    });
  });

  group('Reactions, comments and saves', () {
    final store = AppStore.instance;
    late RecordingRemote remote;

    setUp(() async {
      remote = RecordingRemote();
      store.remote = remote;
      await store.load();
    });

    test('one reaction each, and it can be changed or taken back', () async {
      store.react('post-1', Reaction.inspired);
      expect(store.totalReactions('post-1'), 2); // Hana's, and yours.
      store.react('post-1', Reaction.wow);
      expect(store.totalReactions('post-1'), 2);
      expect(store.reactionCounts('post-1')[Reaction.wow], 1);
      store.react('post-1', null);
      expect(store.totalReactions('post-1'), 1);
      await store.flush();
      expect(remote.reactions.last, ('post-1', null));
    });

    test('comments and saves', () async {
      store.addComment('post-1', 'Beautiful.');
      expect(store.comments('post-1').last.text, 'Beautiful.');
      store.toggleSave('post-1');
      expect(store.isSaved('post-1'), isTrue);
      await store.flush();
      expect(remote.comments.last.text, 'Beautiful.');
      expect(remote.saves.last, ('post-1', true));
    });

    test('replies join the thread, even when answering a reply', () {
      final threads = store.threads('post-1').length;
      final reply = store.addComment('post-1', 'Me too!', replyTo: 'c1');
      expect(reply.parentId, 'c1');
      // Answering a reply stays in the same thread, one level deep.
      final nested = store.addComment(
        'post-1',
        '@Mai good luck',
        replyTo: reply.id,
      );
      expect(nested.parentId, 'c1');
      expect(store.threads('post-1').length, threads);
      expect(
        store.replies('post-1', 'c1').map((c) => c.id),
        containsAll([reply.id, nested.id]),
      );
    });

    test('comments take one reaction each, which can be changed', () {
      final before = store.totalCommentReactions('c1');
      store.reactToComment('c1', Reaction.love);
      expect(store.commentReactionOf('c1'), Reaction.love);
      expect(store.totalCommentReactions('c1'), before + 1);
      store.reactToComment('c1', Reaction.wow);
      expect(store.totalCommentReactions('c1'), before + 1);
      expect(store.commentReactionCounts('c1')[Reaction.wow], 1);
      store.reactToComment('c1', null);
      expect(store.totalCommentReactions('c1'), before);
    });
  });

  group('Friends', () {
    final store = AppStore.instance;
    late RecordingRemote remote;

    setUp(() async {
      remote = RecordingRemote();
      store.remote = remote;
      await store.load();
    });

    test('asking, accepting and ending friendships', () async {
      expect(store.statusOf('p-niran'), FriendStatus.incoming);
      expect(store.friendRequests.map((p) => p.id), ['p-niran']);
      store.addFriend('p-niran'); // Accepts their request.
      expect(store.isFriend('p-niran'), isTrue);

      store.addFriend('p-mai');
      expect(store.statusOf('p-mai'), FriendStatus.requested);
      store.removeFriend('p-hana');
      expect(store.isFriend('p-hana'), isFalse);
      await store.flush();
      expect(remote.friendCalls, [
        'accept p-niran',
        'request p-mai',
        'remove p-hana',
      ]);
    });
  });

  group('Profile', () {
    final store = AppStore.instance;
    late RecordingRemote remote;

    setUp(() async {
      remote = RecordingRemote();
      store.remote = remote;
      await store.load();
    });

    test('edits upload a new photo, then save', () async {
      final bytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
      await store.updateProfile(
        name: 'Kay Een',
        location: 'Cebu, Philippines',
        avatar: Photo.picked(bytes),
      );
      expect(remote.uploads, 1);
      expect(store.me.name, 'Kay Een');
      expect(store.me.base, 'Cebu, Philippines');
      expect(store.me.avatar!.url, isNotNull);
      expect(remote.profiles.last.avatar!.url, store.me.avatar!.url);

      await store.updateProfile(removeAvatar: true);
      expect(store.me.avatar, isNull);
    });

    test('a profile that fails to save keeps the old one', () async {
      store.remote = FailingRemote();
      final before = store.me.name;
      await expectLater(
        store.updateProfile(name: 'Never saved'),
        throwsA(isA<Exception>()),
      );
      expect(store.me.name, before);
    });
  });

  group('Photo safety', () {
    test('uploads lose where, when and on what phone they were taken', () {
      final photo = img.Image(width: 40, height: 20);
      photo.exif.imageIfd.make = 'SecretPhone';
      photo.exif.imageIfd.orientation = 6; // Turned on its side.
      final original = img.encodeJpg(photo);
      String ascii(List<int> b) => String.fromCharCodes(b);
      expect(ascii(original), contains('SecretPhone'));

      final clean = stripPhotoDetails(original);
      expect(ascii(clean), isNot(contains('SecretPhone')));
      expect(ascii(clean), isNot(contains('Exif')));
      final back = img.decodeJpg(clean)!;
      // Turned upright in the pixels, since the turn was in the details.
      expect((back.width, back.height), (20, 40));
    });

    test('something that isn\'t a photo is refused, not uploaded', () {
      expect(
        () => stripPhotoDetails(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<UnreadablePhoto>()),
      );
    });
  });

  group('Blocking, reporting, deleting', () {
    final store = AppStore.instance;
    late RecordingRemote remote;

    setUp(() async {
      remote = RecordingRemote();
      store.remote = remote;
      await store.load();
    });

    test(
      'blocking hides their posts and comments, and ends friendship',
      () async {
        store.saveStory(
          Story(
            id: 's-hana',
            authorId: 'p-hana',
            title: 'Hana\'s',
            subtitle: '',
            cover: Photos.lanHa,
            blocks: const [],
            place: '',
            point: store.home,
            createdAt: DateTime.now(),
            postedAt: DateTime.now(),
          ),
        );
        expect(store.feed.map((p) => p.id), contains('s-hana'));
        expect(store.comments('post-1'), isNotEmpty);

        store.block('p-hana');
        await store.flush();
        expect(store.isBlocked('p-hana'), isTrue);
        expect(store.isFriend('p-hana'), isFalse);
        expect(store.feed.map((p) => p.id), isNot(contains('s-hana')));
        expect(store.comments('post-1'), isEmpty);
        expect(store.blocked.map((p) => p.id), ['p-hana']);

        store.unblock('p-hana');
        expect(store.feed.map((p) => p.id), contains('s-hana'));
        await store.flush();
        expect(remote.safetyCalls, ['block p-hana', 'unblock p-hana']);
      },
    );

    test('you can\'t block yourself', () {
      store.block('me');
      expect(store.isBlocked('me'), isFalse);
    });

    test('deleting a comment takes its replies with it', () async {
      final reply = store.addComment('post-1', 'Thanks!', replyTo: 'c1');
      final mine = store.addComment('post-1', 'Mine.');
      store.deleteComment('post-1', 'c1');
      final left = store.comments('post-1').map((c) => c.id);
      expect(left, isNot(contains('c1')));
      expect(left, isNot(contains(reply.id)));
      expect(left, contains(mine.id));
      await store.flush();
      expect(remote.safetyCalls, contains('delete comment c1'));
    });

    test('reports go to the server', () async {
      await store.report(ReportTarget.comment, 'c1', 'Spam or a scam');
      expect(remote.safetyCalls, ['report comment c1 Spam or a scam']);
    });

    test('deleting the account removes it and forgets everything', () async {
      store.saveStory(draft(store, 's-bye'));
      await store.deleteAccount();
      expect(remote.safetyCalls, ['delete account']);
      expect(store.story('s-bye'), isNull);
      expect(store.loaded, isFalse);
    });
  });

  group('Addresses', () {
    test('only city and province are public', () {
      const a = Address(
        region: 'CALABARZON (Region IV-A)',
        province: 'Batangas',
        city: 'City of Lipa',
        barangay: 'San Isidro',
        street: 'Purok 3, Lot 12 Block 5',
      );
      expect(a.publicLabel, 'City of Lipa, Batangas');
      expect(a.fullLabel, contains('Purok 3'));
      expect(a.fullLabel, contains('Brgy. San Isidro'));
      expect(a.publicLabel, isNot(contains('Purok')));
    });

    test(
      'the place list cascades region → province → city → barangay',
      () async {
        final ph = await PhPlaces.load();
        expect(ph.regions, hasLength(17));
        final calabarzon = ph.regions.firstWhere(
          (r) => r.name.startsWith('CALABARZON'),
        );
        final batangas = ph
            .provincesIn(calabarzon.code)
            .firstWhere((p) => p.name == 'Batangas');
        final lipa = ph
            .citiesIn(regionCode: calabarzon.code, provinceCode: batangas.code)
            .firstWhere((c) => c.name.contains('Lipa'));
        expect(ph.barangaysIn(lipa.code), isNotEmpty);
        // Metro Manila: no provinces, cities straight under the region.
        final ncr = ph.regions.firstWhere((r) => r.name.startsWith('NCR'));
        expect(ph.provincesIn(ncr.code), isEmpty);
        expect(
          ph.citiesIn(regionCode: ncr.code).map((c) => c.name),
          contains('Quezon City'),
        );
      },
    );

    test('Metro Manila cities have no province', () {
      const a = Address(
        region: 'NCR (National Capital Region)',
        city: 'Quezon City',
      );
      expect(a.publicLabel, 'Quezon City, Metro Manila');
    });

    test('outside the Philippines, the country shows', () {
      const a = Address(
        country: 'Canada',
        province: 'Ontario',
        city: 'Toronto',
      );
      expect(a.publicLabel, 'Toronto, Ontario, Canada');
    });
  });

  group('Notifications', () {
    final store = AppStore.instance;
    late RecordingRemote remote;

    setUp(() async {
      remote = RecordingRemote();
      store.remote = remote;
      await store.load();
    });

    test('say what happened in plain words', () {
      AppNotification n(NotificationKind k, [String d = '']) => AppNotification(
        id: 'x',
        kind: k,
        actorId: 'p-hana',
        at: DateTime(2026),
        detail: d,
      );
      expect(
        n(NotificationKind.reaction, 'love').describe(),
        'reacted Love to your post',
      );
      expect(n(NotificationKind.reaction).describe(), 'reacted to your post');
      expect(
        n(NotificationKind.comment, 'Ganda!').describe(),
        'commented on your post: “Ganda!”',
      );
      expect(
        n(NotificationKind.friendRequest).describe(),
        'sent you a friend request',
      );
      expect(
        n(NotificationKind.planCopied, 'Bohol in 3 Days').describe(),
        'copied your plan “Bohol in 3 Days”',
      );
    });

    test('unread count, and opening the list marks them read', () async {
      expect(store.unreadCount, 1);
      store.markNotificationsRead();
      expect(store.unreadCount, 0);
      await store.flush();
      expect(remote.safetyCalls, contains('read notifications'));
    });

    test('new ones arrive live and keep friendships in step', () async {
      remote.push!(
        AppNotification(
          id: 'n-live',
          kind: NotificationKind.friendRequest,
          actorId: 'p-mai',
          at: DateTime.now(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(store.notifications.first.id, 'n-live');
      expect(store.statusOf('p-mai'), FriendStatus.incoming);
      expect(store.incoming.value?.id, 'n-live');
    });

    test('nothing from people you block', () async {
      store.block('p-hana');
      expect(store.notifications.where((n) => n.actorId == 'p-hana'), isEmpty);
    });
  });

  group('Reminders', () {
    final store = AppStore.instance;

    setUp(() async {
      store.remote = RecordingRemote();
      await store.load();
      trip(store, 'tp-now', startOffset: -1);
      store.saveStory(draft(store, 's-draft'));
    });

    test('nudges follow the reminder settings', () {
      store.setReminders(const ReminderSettings());
      final kinds = store.nudges.map((n) => n.kind).toSet();
      expect(kinds, contains(NudgeKind.documentDay));
      expect(kinds, contains(NudgeKind.finishDraft));

      store.setReminders(
        const ReminderSettings(
          afterEachDay: false,
          whenTripEnds: false,
          drafts: false,
        ),
      );
      expect(store.nudges, isEmpty);
      store.setReminders(const ReminderSettings());
    });

    test('a dismissed nudge stays dismissed', () {
      final first = store.nudges.first;
      store.dismissNudge(first.id);
      expect(store.nudges.map((n) => n.id), isNot(contains(first.id)));
    });
  });

  group('Lime & Ink tokens', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final (name, p) in [('light', lightPalette), ('dark', darkPalette)]) {
      test('$name: text pairs meet WCAG AA', () {
        expect(ratio(p.foreground, p.background), greaterThanOrEqualTo(4.5));
        expect(ratio(p.foreground, p.surface), greaterThanOrEqualTo(4.5));
        expect(ratio(p.body, p.surface), greaterThanOrEqualTo(4.5));
        expect(ratio(p.muted, p.background), greaterThanOrEqualTo(4.5));
        expect(ratio(p.muted, p.surface), greaterThanOrEqualTo(4.5));
        expect(ratio(p.foreground, p.surface2), greaterThanOrEqualTo(4.5));
        expect(ratio(p.onAccent, p.accent), greaterThanOrEqualTo(4.5));
        expect(ratio(p.onInkCard, p.inkCard), greaterThanOrEqualTo(4.5));
        expect(ratio(p.inkMuted, p.inkCard), greaterThanOrEqualTo(4.5));
        expect(ratio(p.accent, p.inkCard), greaterThanOrEqualTo(4.5));
      });

      test('$name: input borders and icons meet 3:1', () {
        expect(ratio(p.input, p.surface), greaterThanOrEqualTo(3));
        expect(ratio(p.input, p.background), greaterThanOrEqualTo(3));
      });
    }

    test('lime is never used as text on the light canvas', () {
      expect(
        ratio(lightPalette.accent, lightPalette.background),
        lessThan(4.5),
        reason: 'Lime fails on light, which is why it is only a fill there.',
      );
    });

    test('text sizes snap to the type scale', () {
      expect(OdysseyType.sans(14).fontSize, 13);
      expect(OdysseyType.sans(16).fontSize, 15);
      expect(OdysseyType.sans(18).fontSize, 17);
      expect(OdysseyType.sans(9).fontSize, 12);
      expect(OdysseyType.display(30).fontSize, 32);
    });
  });

  group('Welcome tour', () {
    test('shows when the app opens, before log in', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await IntroPrefs.shouldShowWelcome(), isTrue);
    });

    test("stays away after Don't show this again", () async {
      SharedPreferences.setMockInitialValues({});
      await IntroPrefs.hideForGood();
      expect(await IntroPrefs.shouldShowWelcome(), isFalse);
    });
  });

  group('Logo', () {
    test('home sits on the loop, inside the disc', () {
      final home = MarkGeometry.home;
      final fromCentre = (home - const Offset(50, 50)).distance;
      expect(fromCentre, closeTo(MarkGeometry.ringRadius, 0.001));
      expect(
        fromCentre + MarkGeometry.homeRadius + MarkGeometry.homeGap,
        lessThan(50),
      );
      // Up and to the right.
      expect(home.dx, greaterThan(50));
      expect(home.dy, lessThan(50));
    });

    testWidgets('the mark draws at every point of its animation', (
      tester,
    ) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 1),
      );
      await tester.pumpWidget(
        Center(child: LogoMark(size: 120, animation: controller)),
      );
      for (final v in [0.0, 0.1, 0.3, 0.5, 0.7, 0.8, 0.95, 1.0]) {
        controller.value = v;
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      controller.dispose();
    });
  });

  group('Formatting', () {
    test('times and durations read naturally', () {
      expect(timeLabel(DateTime(2026, 11, 20, 8)), '8:00 AM');
      expect(timeLabel(DateTime(2026, 11, 20, 14, 5)), '2:05 PM');
      expect(timeLabel(DateTime(2026, 11, 20, 0, 30)), '12:30 AM');
      expect(durationLabel(const Duration(minutes: 75)), '1h 15m');
      expect(durationLabel(const Duration(minutes: 45)), '45 min');
      expect(durationLabel(const Duration(days: 4)), '4 days');
      expect(dayLabel(DateTime(2026, 11, 20)), 'Fri, 20 Nov');
    });
  });
}

// Test doubles and fixtures ─────────────────────────────────────────────

Person _person(String id, String name) => Person(
  id: id,
  name: name,
  handle: Person.handleFor(name),
  base: '',
  bio: '',
  tint: Person.tintFor(id),
  style: 'Wayfarer',
);

/// Saves nothing, but remembers what it was asked to save. Loads a small
/// circle: Hana (a friend), Niran (asking to be one), Mai (no one yet), and
/// one post with a reaction and a comment.
class RecordingRemote extends OfflineRemote {
  int uploads = 0;
  final stories = <Story>[];
  final plans = <TripPlan>[];
  final deleted = <String>[];
  final reactions = <(String, Reaction?)>[];
  final comments = <Comment>[];
  final saves = <(String, bool)>[];
  final friendCalls = <String>[];
  final profiles = <Person>[];
  final safetyCalls = <String>[];

  /// Delivers a notification as if it had just arrived.
  void Function(AppNotification)? push;

  @override
  Future<Snapshot> load() async => Snapshot(
    me: _person('me', 'Wayfarer'),
    people: {
      'p-hana': _person('p-hana', 'Hana Ito'),
      'p-niran': _person('p-niran', 'Niran Wongsakul'),
      'p-mai': _person('p-mai', 'Mai Thao'),
    },
    friends: const {
      'p-hana': FriendStatus.friends,
      'p-niran': FriendStatus.incoming,
    },
    reactions: const {
      'post-1': {'p-hana': Reaction.love},
    },
    notifications: [
      AppNotification(
        id: 'n1',
        kind: NotificationKind.reaction,
        actorId: 'p-hana',
        at: DateTime(2026, 1, 2),
        postId: 'post-1',
        detail: 'love',
      ),
    ],
    comments: {
      'post-1': [
        Comment(
          id: 'c1',
          authorId: 'p-hana',
          text: 'Lovely.',
          at: DateTime(2026, 1, 1),
        ),
      ],
    },
  );

  @override
  Future<String> upload(Uint8List bytes) async {
    uploads++;
    return 'https://example.invalid/$uploads.jpg';
  }

  @override
  Future<void> saveProfile(Person me) async => profiles.add(me);
  @override
  Future<void> saveStory(Story story) async => stories.add(story);
  @override
  Future<void> deleteStory(String id) async => deleted.add(id);
  @override
  Future<void> savePlan(TripPlan plan) async => plans.add(plan);
  @override
  Future<void> deletePlan(String id) async => deleted.add(id);
  @override
  Future<void> setReaction(String postId, Reaction? reaction) async =>
      reactions.add((postId, reaction));
  @override
  Future<void> addComment(String postId, Comment comment) async =>
      comments.add(comment);
  @override
  Future<void> setSaved(String postId, bool saved) async =>
      saves.add((postId, saved));
  @override
  Future<void> requestFriend(String personId) async =>
      friendCalls.add('request $personId');
  @override
  Future<void> acceptFriend(String personId) async =>
      friendCalls.add('accept $personId');
  @override
  Future<void> removeFriend(String personId) async =>
      friendCalls.add('remove $personId');
  @override
  Future<void> block(String personId) async =>
      safetyCalls.add('block $personId');
  @override
  Future<void> unblock(String personId) async =>
      safetyCalls.add('unblock $personId');
  @override
  Future<void> deleteComment(String commentId) async =>
      safetyCalls.add('delete comment $commentId');
  @override
  Future<void> report(ReportTarget target, String id, String reason) async =>
      safetyCalls.add('report ${target.name} $id $reason');
  @override
  Future<void> deleteAccount() async => safetyCalls.add('delete account');
  @override
  Future<void> markNotificationsRead() async =>
      safetyCalls.add('read notifications');
  @override
  void Function() watchNotifications(void Function(AppNotification) onNew) {
    push = onNew;
    return () => push = null;
  }
}

/// Like being offline: every save fails.
class FailingRemote extends RecordingRemote {
  @override
  Future<void> savePlan(TripPlan plan) => throw Exception('offline');
  @override
  Future<void> saveProfile(Person me) => throw Exception('offline');
}

Story draft(AppStore store, String id) => Story(
  id: id,
  authorId: 'me',
  title: 'Test story',
  subtitle: 'A line',
  cover: Photos.lanHa,
  blocks: const [
    TextBlock('Hello **road**.'),
    ImageBlock(Photos.trangAn, caption: 'Boats'),
    TextBlock('More *words*.'),
  ],
  place: 'Cát Bà',
  point: store.home,
  createdAt: DateTime.now(),
  published: false,
);

/// A two-day trip starting [startOffset] days from today, one stop a day.
TripPlan trip(
  AppStore store,
  String id, {
  required int startOffset,
  String author = 'me',
  bool posted = false,
}) {
  final p = TripPlan(
    id: id,
    authorId: author,
    title: id,
    summary: '',
    cover: Photos.lanHa,
    start: store.today.add(Duration(days: startOffset)),
    days: [
      for (var i = 0; i < 2; i++)
        PlanDay(
          id: '$id-d$i',
          stops: [
            Stop(
              id: '$id-s$i',
              name: 'Stop $i',
              minutes: 600,
              point: store.home,
            ),
          ],
        ),
    ],
    posted: posted,
    postedAt: posted ? DateTime.now() : null,
  );
  store.restorePlan(p);
  return p;
}

/// A Photon answer shaped like the real one.
String _photon(List<Map<String, Object?>> places) => jsonEncode({
  'type': 'FeatureCollection',
  'features': [
    for (final p in places)
      {
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [p['lon'], p['lat']],
        },
        'properties': {
          for (final e in p.entries)
            if (e.key != 'lat' && e.key != 'lon') e.key: e.value,
        },
      },
  ],
});

void placeSearchTests() {
  group('Place search', () {
    final answer = _photon([
      {
        'name': 'Kayangan Lake',
        'osm_key': 'water',
        'osm_value': 'lake',
        'type': 'other',
        'city': 'Coron',
        'county': 'Palawan',
        'country': 'Philippines',
        'countrycode': 'PH',
        'extent': [120.221, 11.956, 120.225, 11.951],
        'lat': 11.9538,
        'lon': 120.2231,
      },
      {
        'name': 'Baguio Villa',
        'osm_key': 'landuse',
        'osm_value': 'residential',
        'type': 'locality',
        'country': 'China',
        'countrycode': 'CN',
        'lat': 22.2623,
        'lon': 114.1337,
      },
      {
        'name': 'SM Mall of Asia',
        'osm_key': 'shop',
        'osm_value': 'mall',
        'type': 'house',
        'city': 'Pasay',
        'state': 'Metro Manila',
        'country': 'Philippines',
        'countrycode': 'PH',
        'lat': 14.5352,
        'lon': 120.9816,
      },
      {
        'name': 'SM Mall of Asia',
        'osm_key': 'highway',
        'osm_value': 'bus_stop',
        'type': 'house',
        'city': 'Pasay',
        'country': 'Philippines',
        'countrycode': 'PH',
        'lat': 14.5348,
        'lon': 120.9835,
      },
      {
        'name': 'Baguio',
        'osm_key': 'place',
        'osm_value': 'city',
        'type': 'city',
        'state': 'Cordillera Administrative Region',
        'country': 'Philippines',
        'countrycode': 'PH',
        'extent': [120.54, 16.44, 120.64, 16.36],
        'lat': 16.412,
        'lon': 120.5934,
      },
      {'osm_key': 'place', 'countrycode': 'PH', 'lat': 10.0, 'lon': 123.0},
    ]);

    test('keeps Southeast Asia, drops repeats and nameless places', () {
      final found = PlaceSearch.parse(answer);
      expect(found.map((r) => r.name), [
        'Kayangan Lake',
        'SM Mall of Asia',
        'Baguio',
      ]);
    });

    test('reads where a place is, its kind and its area', () {
      final found = PlaceSearch.parse(answer);
      final lake = found[0];
      expect(lake.detail, 'Coron, Palawan, Philippines');
      expect(lake.kind, PlaceKind.water);
      expect(lake.point.latitude, closeTo(11.9538, 1e-6));
      expect(lake.extent!.north, closeTo(11.956, 1e-6));
      expect(lake.extent!.west, closeTo(120.221, 1e-6));
      expect(lake.isArea, isTrue);

      final mall = found[1];
      expect(mall.detail, 'Pasay, Metro Manila, Philippines');
      expect(mall.kind, PlaceKind.spot);
      expect(mall.isArea, isFalse);
      expect(mall.zoom, 16);

      final city = found[2];
      expect(city.kind, PlaceKind.city);
      expect(city.detail, 'Cordillera Administrative Region, Philippines');
      expect(city.isArea, isTrue);
    });

    test('asks Southeast Asia and the Philippines, near the map', () async {
      final asked = <Uri>[];
      final before = PlaceSearch.client;
      addTearDown(() => PlaceSearch.client = before);
      PlaceSearch.client = MockClient((request) async {
        asked.add(request.url);
        return http.Response.bytes(utf8.encode(answer), 200);
      });
      final found = await PlaceSearch.find(
        ' Baguio ',
        near: const LatLng(16.4, 120.6),
      );
      expect(found.map((r) => r.name), [
        'Kayangan Lake',
        'SM Mall of Asia',
        'Baguio',
      ]);
      expect(asked.map((u) => u.queryParameters['bbox']), {
        '92,-11.5,141.1,28.6',
        '116.9,4.5,126.7,21.2',
      });
      for (final u in asked) {
        expect(u.host, 'photon.komoot.io');
        expect(u.queryParameters['q'], 'Baguio');
        expect(u.queryParameters['lat'], '16.4000');
        expect(u.queryParameters['lon'], '120.6000');
        expect(u.queryParameters['lang'], 'en');
      }
    });

    test('notable Philippine places come first, others keep their place', () {
      PlaceResult place(
        String name,
        String country,
        PlaceKind kind,
        double lat,
      ) => PlaceResult(
        name: name,
        detail: '',
        point: LatLng(lat, 120),
        kind: kind,
        country: country,
      );
      final villageId = place('Kayangan', 'ID', PlaceKind.neighbourhood, -8);
      final lake = place('Kayangan Lake', 'PH', PlaceKind.water, 11.95);
      final fuzzy = place('Kapangan', 'PH', PlaceKind.town, 16.6);
      expect(PlaceSearch.rank('Kayangan', [villageId], [lake, fuzzy]), [
        lake,
        villageId,
      ]);

      // When Southeast Asia's answer already has the Philippines, its
      // order stands: the barangay before schools named after it.
      final lahug = place('Lahug', 'PH', PlaceKind.neighbourhood, 10.33);
      final school = place('Lahug High School', 'PH', PlaceKind.spot, 10.32);
      expect(PlaceSearch.rank('Lahug', [lahug, school], [school, lahug]), [
        lahug,
        school,
      ]);

      final baliId = place('Bali', 'ID', PlaceKind.province, -8.4);
      final hamlet = place('Bali', 'PH', PlaceKind.neighbourhood, 10.5);
      final food = place('Bali Grill', 'PH', PlaceKind.food, 14.5);
      expect(PlaceSearch.rank('Bali', [baliId], [hamlet, food]), [
        baliId,
        hamlet,
        food,
      ]);
    });

    test('says when the search service fails', () async {
      final before = PlaceSearch.client;
      addTearDown(() => PlaceSearch.client = before);
      PlaceSearch.client = MockClient(
        (request) async => http.Response('busy', 503),
      );
      expect(
        () => PlaceSearch.find('Siargao'),
        throwsA(isA<PlaceSearchException>()),
      );
    });

    test('waits for at least two letters', () async {
      final before = PlaceSearch.client;
      addTearDown(() => PlaceSearch.client = before);
      var calls = 0;
      PlaceSearch.client = MockClient((request) async {
        calls++;
        return http.Response('{}', 200);
      });
      expect(await PlaceSearch.find(' S '), isEmpty);
      expect(calls, 0);
    });
  });
}

void writingAndMapTests() {
  group('Lining up paragraphs', () {
    test('a paragraph is split out from its neighbours', () {
      const text = 'First one.\n\nSecond one.\n\nThird one.';
      final parts = splitParagraph(text, text.indexOf('Second') + 3);
      expect(parts.before, 'First one.');
      expect(parts.current, 'Second one.');
      expect(parts.after, 'Third one.');
    });

    test('a single paragraph has nothing before or after', () {
      final parts = splitParagraph('Only one.', 4);
      expect(parts.before, isEmpty);
      expect(parts.current, 'Only one.');
      expect(parts.after, isEmpty);
    });

    test('neighbours that line up the same way are saved together', () {
      final photo = ImageBlock(Photos.coverFor('x'));
      final joined = joinParagraphs([
        const TextBlock('A'),
        const TextBlock('B'),
        const TextBlock('C', align: ParagraphAlign.center),
        photo,
        const TextBlock('D', align: ParagraphAlign.justify),
        const TextBlock('E', align: ParagraphAlign.justify),
      ]);
      expect(joined, hasLength(4));
      expect((joined[0] as TextBlock).text, 'A\n\nB');
      expect((joined[1] as TextBlock).align, ParagraphAlign.center);
      expect(joined[2], same(photo));
      expect((joined[3] as TextBlock).text, 'D\n\nE');
      expect((joined[3] as TextBlock).align, ParagraphAlign.justify);
    });

    test('alignment maps to how text is drawn', () {
      expect(textAlignOf(ParagraphAlign.justify), TextAlign.justify);
      expect(textAlignOf(ParagraphAlign.center), TextAlign.center);
      expect(const TextBlock('x').align, ParagraphAlign.left);
    });
  });

  group('Categories', () {
    test('each is saved by its id and read back', () {
      for (final c in PostCategory.values) {
        expect(PostCategory.fromId(c.id), c);
      }
      expect(PostCategory.fromId('nonsense'), isNull);
      expect(PostCategory.most, 3);
    });

    test('a story keeps its categories through a copy', () {
      final s = Story(
        id: 's-cat',
        authorId: 'me',
        title: 'Coron',
        subtitle: 'Lagoons',
        cover: Photos.coverFor('Coron'),
        blocks: const [TextBlock('Blue.')],
        place: 'Coron',
        point: const LatLng(11.95, 120.22),
        createdAt: DateTime(2026, 12, 1),
        categories: const [PostCategory.beach, PostCategory.islands],
      );
      expect(s.copyWith(title: 'Coron again').categories, [
        PostCategory.beach,
        PostCategory.islands,
      ]);
    });
  });

  group('Map pins', () {
    // Kiltepan Peak and Batad are about 15 km apart; Coron is far away.
    const kiltepan = (LatLng(17.08, 120.92), 2);
    const batad = (LatLng(16.93, 121.06), 9);
    const coron = (LatLng(11.95, 120.22), 0);
    List<List<(LatLng, int)>> at(double zoom) => clusterPins(
      [kiltepan, batad, coron],
      point: (p) => p.$1,
      weight: (p) => p.$2,
      crs: const Epsg3857(),
      zoom: zoom,
    );

    test('zoomed out, nearby pins gather and the popular one leads', () {
      final groups = at(5);
      expect(groups, hasLength(2));
      expect(groups.first, [batad, kiltepan]);
      expect(groups.last, [coron]);
    });

    test('zoomed in, every pin stands alone', () {
      expect(at(12), hasLength(3));
    });
  });

  group('Map data rows', () {
    const uid = '11111111-2222-3333-4444-555555555555';

    test('a pin goes to a row and comes back the same', () {
      const pin = MapPin(
        id: '1733040000000',
        name: 'Kawasan Falls',
        point: LatLng(9.8, 123.37),
        country: 'Philippines',
        placeId: 'maptiler:123',
      );
      final row = SupabaseMapCloud.pinRow(pin, uid);
      expect(row['owner_id'], uid);
      expect(row['place_id'], 'maptiler:123');
      final back = SupabaseMapCloud.pinFromRow(row);
      expect(back.toJson(), pin.toJson());
    });

    test('your photos are "me"; friends keep their id', () {
      Map<String, dynamic> row(String owner) => {
        'id': 'aaaa',
        'owner_id': owner,
        'photo_url':
            'https://x.supabase.co/storage/v1/object/public/media/$owner/p.jpg',
        'lat': 9.8,
        'lng': 123.37,
        'country': 'PH',
        'taken_at': '2026-12-01T08:00:00Z',
      };
      final GalleryPhoto mine = SupabaseMapCloud.photoFromRow(row(uid), uid);
      expect(mine.userId, 'me');
      expect(mine.thumbUrl, mine.fullUrl);
      final friend = SupabaseMapCloud.photoFromRow(row('friend-id'), uid);
      expect(friend.userId, 'friend-id');
      expect(friend.takenAt, DateTime.utc(2026, 12, 1, 8));
    });

    test('a trail goes to a row and comes back the same', () {
      final trail = MapTrail(
        points: const [LatLng(14.59, 120.97), LatLng(14.58, 120.98)],
        photos: const {'aaaa': 1},
        savedAt: DateTime.utc(2026, 12, 1, 9),
      );
      // The database hands JSON back, so go through JSON like it does.
      final row = jsonDecode(
        jsonEncode(SupabaseMapCloud.trailRow(trail, uid)),
      ) as Map<String, dynamic>;
      final back = SupabaseMapCloud.trailFromRow(row);
      expect(back.points, trail.points);
      expect(back.photos, trail.photos);
      expect(back.savedAt, trail.savedAt);
    });

    test('only files in the media bucket have a path to remove', () {
      expect(
        SupabaseMapCloud.mediaPath(
          'https://x.supabase.co/storage/v1/object/public/media/$uid/p.jpg',
        ),
        '$uid/p.jpg',
      );
      expect(SupabaseMapCloud.mediaPath('https://example.com/p.jpg'), isNull);
    });

    test('offline, the map keeps its data on the phone', () {
      expect(OfflineRemote().mapCloud, isNull);
    });
  });

  group('Pinning a story on the map', () {
    String photon(Map<String, Object?> properties) => jsonEncode({
      'features': [
        {
          'geometry': {
            'coordinates': [123.3, 10.9],
          },
          'properties': properties,
        },
      ],
    });

    test('a town is named with its province', () {
      expect(
        PlaceSearch.pinName(
          photon({
            'name': 'Cadiz',
            'type': 'city',
            'state': 'Negros Occidental',
            'countrycode': 'PH',
          }),
        ),
        'Cadiz, Negros Occidental',
      );
    });

    test('a road or house is named by its town instead', () {
      expect(
        PlaceSearch.pinName(
          photon({
            'name': 'Rizal Street',
            'type': 'street',
            'city': 'Cadiz',
            'state': 'Negros Occidental',
            'countrycode': 'PH',
          }),
        ),
        'Cadiz, Negros Occidental',
      );
    });

    test('a landmark keeps its own name, then its town', () {
      expect(
        PlaceSearch.pinName(
          photon({
            'name': 'Kawasan Falls',
            'type': 'other',
            'city': 'Badian',
            'state': 'Cebu',
            'countrycode': 'PH',
          }),
        ),
        'Kawasan Falls, Badian',
      );
    });

    test('nothing to name, or outside Southeast Asia, leaves it blank', () {
      expect(PlaceSearch.pinName('{"features": []}'), isNull);
      expect(PlaceSearch.pinName('not json'), isNull);
      expect(
        PlaceSearch.pinName(
          photon({'name': 'Tokyo', 'type': 'city', 'countrycode': 'JP'}),
        ),
        isNull,
      );
    });

    test('starting a story opens the map to pin it', () {
      final store = AppStore.instance;
      store.tab.value = 0;
      store.pinRequested.value = false;
      store.pinOnMap();
      expect(store.tab.value, 1);
      expect(store.pinRequested.value, isTrue);
      store.pinRequested.value = false;
      store.tab.value = 0;
    });
  });
}
