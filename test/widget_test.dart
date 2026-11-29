import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odyssey/auth/validators.dart';
import 'package:odyssey/data/app_store.dart';
import 'package:odyssey/data/intro_prefs.dart';
import 'package:odyssey/data/models.dart';
import 'package:odyssey/data/sample.dart';
import 'package:odyssey/theme/odyssey_theme.dart';
import 'package:odyssey/widgets/kit.dart';
import 'package:odyssey/widgets/photo.dart';
import 'package:odyssey/widgets/rich_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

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

  group('Sample data', () {
    final store = AppStore.instance;

    test('every reference resolves', () {
      for (final s in Sample.stories) {
        s.writerIds.forEach(store.person);
      }
      for (final p in Sample.plans) {
        store.person(p.authorId);
        p.companionIds.forEach(store.person);
        expect(p.days, isNotEmpty, reason: p.id);
      }
      for (final item in Sample.schedule) {
        item.peopleIds.forEach(store.person);
      }
      for (final e in Sample.comments.entries) {
        expect(store.post(e.key), isNotNull, reason: e.key);
        for (final c in e.value) {
          store.person(c.authorId);
        }
      }
    });

    test('ids are unique', () {
      Iterable<String> ids(Iterable<String> all) => all;
      final all = [
        ...ids(Sample.stories.map((s) => s.id)),
        ...ids(Sample.plans.map((p) => p.id)),
        ...ids(Sample.schedule.map((s) => s.id)),
        for (final p in Sample.plans) ...p.days.map((d) => d.id),
        for (final p in Sample.plans) ...p.stops.map((s) => s.id),
      ];
      expect(all.toSet().length, all.length);
    });

    test('every photo has a file and a credit', () {
      final used = <Photo>{
        ...Photos.covers,
        for (final p in Sample.people) p.cover,
        for (final s in Sample.stories) ...s.photos,
        for (final p in Sample.plans) ...[p.cover, ...p.photos],
      };
      final credits = File('assets/photos/CREDITS.md').readAsStringSync();
      for (final photo in used) {
        expect(
          File('assets/photos/${photo.name}.jpg').existsSync(),
          isTrue,
          reason: photo.name,
        );
        expect(credits, contains('`${photo.name}.jpg`'));
      }
    });
  });

  group('Stories', () {
    final store = AppStore.instance;

    Story draft(String id) => Story(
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

    test('a draft stays off the feed until it is published', () {
      store.saveStory(draft('s-test'));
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
      final s = draft('s-photos');
      expect(s.photos, [Photos.lanHa, Photos.trangAn]);
      expect(s.plainText, 'Hello road.\n\nMore words.');
    });

    test('a deleted story can be put back', () {
      store.saveStory(draft('s-delete'));
      final removed = store.deleteStory('s-delete');
      expect(store.story('s-delete'), isNull);
      store.saveStory(removed!);
      expect(store.story('s-delete'), isNotNull);
    });

    test('a collaborator sees the story among their own', () {
      expect(store.myStories.map((s) => s.id), contains('s-hoian'));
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
      final hanoi = store.plan('tp-hanoi')!; // Day 2 is today.
      final now = DateTime.now();
      expect(hanoi.canDocument(0, now), isTrue);
      expect(hanoi.canDocument(1, now), isTrue);
      expect(hanoi.canPost(now), isTrue);
      final hagiang = store.plan('tp-hagiang')!; // Starts in two days.
      expect(hagiang.canDocument(0, now), isFalse);
      expect(hagiang.canPost(now), isFalse);
      expect(hagiang.stage(now), PlanStage.upcoming);
    });

    test('a posted plan is on the feed and can no longer change', () {
      final p = store.plan('tp-ninhbinh')!;
      store.documentDay(p.id, 1, note: 'Bikes in Tam Cốc.', photos: const []);
      store.postPlan(p.id);
      final posted = store.plan(p.id)!;
      expect(posted.posted, isTrue);
      expect(store.feed.first.id, p.id);
      store.editPlan(p.id, title: 'Changed');
      expect(store.plan(p.id)!.title, 'Ninh Bình Weekend');
    });

    test('copying a plan takes the route, not the photos or notes', () {
      final copy = store.copyPlan('tp-maehongson');
      final source = store.plan('tp-maehongson')!;
      expect(copy.authorId, 'me');
      expect(copy.posted, isFalse);
      expect(copy.stops.length, source.stops.length);
      expect(copy.photos, isEmpty);
      expect(copy.days.every((d) => d.note.isEmpty), isTrue);
      expect(copy.start.isAfter(DateTime.now()), isTrue);
    });
  });

  group('Schedule', () {
    final store = AppStore.instance;

    test('upcoming starts today; the past is in the archive', () {
      final today = store.today;
      expect(store.upcoming.every((s) => !s.start.isBefore(today)), isTrue);
      expect(store.archive().every((s) => s.start.isBefore(today)), isTrue);
      expect(store.archive().map((s) => s.id), contains('sc-duonglam'));
    });

    test('the archive can be searched by place or friend', () {
      expect(store.archive('sơn tây').map((s) => s.id), ['sc-duonglam']);
      expect(store.archive('hana').map((s) => s.id), contains('sc-cooking'));
      expect(store.archive('nowhere at all'), isEmpty);
    });

    test('something that did not happen can be moved, or done again', () {
      final when = store.today.add(const Duration(days: 2, hours: 9));
      store.moveScheduleItem('sc-westlake', when);
      expect(store.upcoming.map((s) => s.id), contains('sc-westlake'));

      final again = store.repeatScheduleItem('sc-cooking', when);
      expect(store.scheduleItem('sc-cooking'), isNotNull);
      expect(store.scheduleItem(again.id)!.start, when);
    });

    test('plan days show on their dates', () {
      final hagiang = store.plan('tp-hagiang')!;
      final days = store.planDaysOn(hagiang.dateOf(1));
      expect(days.any((d) => d.$1.id == hagiang.id && d.$2 == 1), isTrue);
    });
  });

  group('Reactions, comments and saves', () {
    final store = AppStore.instance;

    test('one reaction each, and it can be changed or taken back', () {
      final before = store.totalReactions('s-rinjani');
      store.react('s-rinjani', Reaction.inspired);
      expect(store.totalReactions('s-rinjani'), before + 1);
      store.react('s-rinjani', Reaction.wow);
      expect(store.totalReactions('s-rinjani'), before + 1);
      store.react('s-rinjani', null);
      expect(store.totalReactions('s-rinjani'), before);
    });

    test('comments and saves', () {
      store.addComment('s-pakbeng', 'Beautiful.');
      expect(store.comments('s-pakbeng').last.text, 'Beautiful.');
      store.toggleSave('s-pakbeng');
      expect(store.isSaved('s-pakbeng'), isTrue);
    });

    test('replies join the thread, even when answering a reply', () {
      final threads = store.threads('s-mapileng').length;
      final reply = store.addComment('s-mapileng', 'Me too!', replyTo: 'c1');
      expect(reply.parentId, 'c1');
      // Answering a reply stays in the same thread, one level deep.
      final nested = store.addComment(
        's-mapileng',
        '@Mai good luck',
        replyTo: 'c1r1',
      );
      expect(nested.parentId, 'c1');
      expect(store.threads('s-mapileng').length, threads);
      expect(
        store.replies('s-mapileng', 'c1').map((c) => c.id),
        containsAll(['c1r1', reply.id, nested.id]),
      );
    });

    test('comments take one reaction each, which can be changed', () {
      final before = store.totalCommentReactions('c2');
      store.reactToComment('c2', Reaction.love);
      expect(store.commentReactionOf('c2'), Reaction.love);
      expect(store.totalCommentReactions('c2'), before + 1);
      store.reactToComment('c2', Reaction.wow);
      expect(store.totalCommentReactions('c2'), before + 1);
      expect(store.commentReactionCounts('c2')[Reaction.wow], 1);
      store.reactToComment('c2', null);
      expect(store.totalCommentReactions('c2'), before);
    });
  });

  group('Reminders', () {
    final store = AppStore.instance;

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

  group('Intro tour', () {
    test('plays after sign up, not on a first log in', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await IntroPrefs.shouldShow(afterSignUp: true), isTrue);
      expect(await IntroPrefs.shouldShow(afterSignUp: false), isFalse);
    });

    test('comes back on later log ins once seen', () async {
      SharedPreferences.setMockInitialValues({});
      await IntroPrefs.markSeen();
      expect(await IntroPrefs.shouldShow(afterSignUp: false), isTrue);
    });

    test("stays away after Don't show this again", () async {
      SharedPreferences.setMockInitialValues({});
      await IntroPrefs.markSeen();
      await IntroPrefs.hideForGood();
      expect(await IntroPrefs.shouldShow(afterSignUp: false), isFalse);
      expect(await IntroPrefs.shouldShow(afterSignUp: true), isFalse);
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
