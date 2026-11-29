import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Odyssey's Supabase project. The publishable key is meant to ship inside
/// apps: every table is protected by row-level security, so it can only do
/// what a signed-in person is allowed to. Never put the secret key here.
abstract final class Backend {
  static const url = 'https://utawljlztfnljigduycp.supabase.co';
  static const publishableKey =
      'sb_publishable_OfrcjOVeOkQ9BpzwAmnL8w_AzWAx86Q';

  /// The bucket photos are uploaded to.
  static const mediaBucket = 'media';

  /// Where people can write to you, shown on the privacy page. Fill this
  /// in with a contact address before sharing the app widely.
  static const supportEmail = '';

  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    await Supabase.initialize(url: url, publishableKey: publishableKey);
    _ready = true;
  }

  static SupabaseClient get client => Supabase.instance.client;
}

final _random = Random.secure();

/// A random v4 UUID, so new things have their final id before they reach
/// the server.
String newUuid() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// Signing up, in and out, and changing your email or password.
abstract final class AuthService {
  static GoTrueClient get _auth => Backend.client.auth;

  static Session? get session => _auth.currentSession;
  static User? get user => _auth.currentUser;
  static String? get email => user?.email;

  static Future<void> signIn({
    required String email,
    required String password,
  }) => _auth.signInWithPassword(email: email.trim(), password: password);

  /// Creates the account. True when it's ready to use straight away; false
  /// when Supabase has emailed a link to confirm it first.
  static Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim()},
    );
    return res.session != null;
  }

  static Future<void> sendPasswordReset(String email) =>
      _auth.resetPasswordForEmail(email.trim());

  static Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on AuthException {
      // Signed out on this phone either way.
    }
  }

  /// Supabase emails the new address (and, with secure change on, the old
  /// one) to confirm; the change applies once confirmed.
  static Future<void> changeEmail(String email) =>
      _auth.updateUser(UserAttributes(email: email.trim()));

  /// Checks the current password by signing in with it, then sets the new
  /// one, so a phone left unlocked can't be used to take the account.
  static Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    await _auth.signInWithPassword(email: email!, password: current);
    await _auth.updateUser(UserAttributes(password: next));
  }

  /// A message a person can act on, from whatever went wrong.
  static String explain(Object error) {
    if (error is AuthException) {
      final m = error.message.toLowerCase();
      if (m.contains('invalid login')) {
        return 'That email and password don\'t match an account.';
      }
      if (m.contains('not confirmed')) {
        return 'Confirm your email first — the link is in your inbox.';
      }
      if (m.contains('already registered') || m.contains('already exists')) {
        return 'There\'s already an account with that email. Log in instead.';
      }
      if (m.contains('rate limit') || error.statusCode == '429') {
        return 'Too many tries just now. Wait a minute, then try again.';
      }
      if (m.contains('should be different')) {
        return 'Pick a new password that\'s different from the old one.';
      }
      if (m.contains('password')) return error.message;
      return error.message;
    }
    final text = '$error'.toLowerCase();
    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('failed host lookup') ||
        text.contains('clientexception')) {
      return 'No connection. Check your internet and try again.';
    }
    return 'Something went wrong. Try again.';
  }
}

/// "Remember me": when it's off, the next launch starts signed out.
abstract final class AuthPrefs {
  static const _key = 'auth.remember';

  static Future<bool> remember() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    } on Exception {
      return true;
    }
  }

  static Future<void> setRemember(bool value) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, value);
    } on Exception {
      // Not remembered; it defaults to on.
    }
  }
}
