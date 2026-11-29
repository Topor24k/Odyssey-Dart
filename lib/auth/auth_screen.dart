import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_shell.dart';
import '../data/app_store.dart';
import '../intro/reminders_setup.dart';
import 'auth_widgets.dart' show Mist;
import 'auth_widgets.dart';
import 'login_form.dart';
import 'signup_form.dart';

enum AuthMode { signIn, signUp }

/// Log in and sign up, in a minimalist style: big titles on the page
/// colour, underline fields and pill buttons. The two forms cross-fade.
///
/// Opened from the welcome tour (or straight from the splash when the tour
/// is off). After signing up you choose your reminders; after logging in you
/// go straight to the journal.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.initialMode = AuthMode.signIn});

  final AuthMode initialMode;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late AuthMode _mode = widget.initialMode;
  final _scroll = ScrollController();

  /// Put into the log in form, e.g. after signing up.
  String _prefillEmail = '';

  /// The first form waits a beat after launch before it staggers in.
  bool _firstForm = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _switchTo(AuthMode mode) {
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _firstForm = false;
    });
    // Each form starts from its title, wherever the last one was scrolled.
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Into the app, once the journal has loaded — by way of choosing
  /// reminders, after signing up. Clears the welcome tour and this screen
  /// off the back stack.
  Future<void> _enterJournal(String name, {required bool signedUp}) async {
    HapticFeedback.mediumImpact();
    await AppStore.instance.load();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (context, _, _) =>
            signedUp ? RemindersSetupScreen(name: name) : const AppShell(),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
      (_) => false,
    );
  }

  /// The account needs its email confirmed before it can be used.
  Future<void> _confirmEmail(String email) async {
    setState(() => _prefillEmail = email);
    _switchTo(AuthMode.signIn);
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Check your inbox'),
        content: Text(
          'We sent a link to $email. Open it to confirm your account, then '
          'log in here.',
          style: TextStyle(color: Mist.soft, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signUp = _mode == AuthMode.signUp;
    final entranceDelay = Duration(milliseconds: _firstForm ? 150 : 60);

    return PopScope(
      // Back from sign up returns to log in — unless sign up is where you
      // came in, from the welcome tour.
      canPop: !signUp || widget.initialMode == AuthMode.signUp,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _switchTo(AuthMode.signIn);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Mist.base,
        ),
        child: Scaffold(
          backgroundColor: Mist.base,
          body: LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
              controller: _scroll,
              child: ConstrainedBox(
                // At least a screen tall, so the footer rests at the
                // bottom; taller (and scrollable) when the keyboard takes
                // the room.
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            32,
                            MediaQuery.paddingOf(context).top,
                            32,
                            MediaQuery.paddingOf(context).bottom,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 360),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            layoutBuilder: (current, previous) => Stack(
                              fit: StackFit.expand,
                              children: [...previous, ?current],
                            ),
                            child: signUp
                                ? SignUpForm(
                                    key: const ValueKey(AuthMode.signUp),
                                    entranceDelay: entranceDelay,
                                    onLogIn: () => _switchTo(AuthMode.signIn),
                                    onCreated: (name) =>
                                        _enterJournal(name, signedUp: true),
                                    onConfirmEmail: _confirmEmail,
                                  )
                                : LoginForm(
                                    key: ValueKey('signIn-$_prefillEmail'),
                                    initialEmail: _prefillEmail,
                                    entranceDelay: entranceDelay,
                                    onSignUp: () => _switchTo(AuthMode.signUp),
                                    onSignedIn: (name) =>
                                        _enterJournal(name, signedUp: false),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
