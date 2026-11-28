import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers, on this phone, whether the welcome tour has played and whether
/// you asked not to see it again.
abstract final class IntroPrefs {
  static const _seenKey = 'intro.seen';
  static const _hiddenKey = 'intro.hidden';

  /// The tour plays after you sign up, and after later log ins until you
  /// tick "Don't show this again".
  static Future<bool> shouldShow({required bool afterSignUp}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_hiddenKey) ?? false) return false;
      return afterSignUp || (prefs.getBool(_seenKey) ?? false);
    } on Exception catch (e) {
      debugPrint('Intro preferences unavailable: $e');
      return afterSignUp;
    }
  }

  static Future<void> markSeen() => _setBool(_seenKey, true);

  static Future<void> hideForGood() => _setBool(_hiddenKey, true);
}

/// Which reminders show on Home, chosen at the end of the welcome tour and
/// changeable from your profile.
@immutable
class ReminderSettings {
  const ReminderSettings({
    this.afterEachDay = true,
    this.whenTripEnds = true,
    this.drafts = true,
  });

  /// "Write up today" once a planned day has come.
  final bool afterEachDay;

  /// "Post your trip" once the last day has passed.
  final bool whenTripEnds;

  /// "Your draft is waiting" for unpublished stories.
  final bool drafts;

  ReminderSettings copyWith({
    bool? afterEachDay,
    bool? whenTripEnds,
    bool? drafts,
  }) => ReminderSettings(
    afterEachDay: afterEachDay ?? this.afterEachDay,
    whenTripEnds: whenTripEnds ?? this.whenTripEnds,
    drafts: drafts ?? this.drafts,
  );
}

abstract final class ReminderPrefs {
  static const _day = 'reminders.afterEachDay';
  static const _trip = 'reminders.whenTripEnds';
  static const _drafts = 'reminders.drafts';

  static Future<ReminderSettings> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return ReminderSettings(
        afterEachDay: p.getBool(_day) ?? true,
        whenTripEnds: p.getBool(_trip) ?? true,
        drafts: p.getBool(_drafts) ?? true,
      );
    } on Exception catch (e) {
      debugPrint('Reminder preferences unavailable: $e');
      return const ReminderSettings();
    }
  }

  static Future<void> save(ReminderSettings r) async {
    await _setBool(_day, r.afterEachDay);
    await _setBool(_trip, r.whenTripEnds);
    await _setBool(_drafts, r.drafts);
  }
}

Future<void> _setBool(String key, bool value) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  } on Exception catch (e) {
    debugPrint('Could not save preference $key: $e');
  }
}
