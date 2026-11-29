import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_shell.dart';
import '../auth/auth_screen.dart';
import '../data/app_store.dart';
import '../data/backend.dart';
import '../data/intro_prefs.dart';
import '../theme/odyssey_theme.dart';
import '../widgets/logo.dart';
import 'welcome_screen.dart';

/// System bar icons that read on the page colour.
SystemUiOverlayStyle pageBars() =>
    (AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
        .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AppColors.background,
        );

/// What you see as Odyssey opens: the logo plays once while the app finds
/// out where to go. Signed in: straight to your journal, loaded while the
/// logo plays. Signed out: the logo flies up into the welcome tour's header
/// (or the app opens log in, if the tour is off). A tap skips ahead.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _logo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  final Future<Widget> _next = _whereNext();
  bool _left = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppMotion.reduced(context)) {
        _logo.value = 1;
        Future.delayed(const Duration(milliseconds: 500), _leave);
      } else {
        _logo.forward().whenComplete(
          () => Future.delayed(const Duration(milliseconds: 260), _leave),
        );
      }
    });
  }

  @override
  void dispose() {
    _logo.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_left || !mounted) return;
    _left = true;
    final next = await _next;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 760),
        pageBuilder: (context, _, _) => next,
        transitionsBuilder: (context, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Interval(0.3, 1, curve: Curves.easeOut),
          ),
          child: child,
        ),
      ),
    );
  }

  void _skip() {
    if (_logo.value < 0.5) return;
    _logo.value = 1;
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pageBars(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: Center(
            child: Hero(
              tag: logoHeroTag,
              child: SizedBox(
                height: 64,
                child: FittedBox(
                  child: OdysseyLogo(height: 64, animation: _logo),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the app opens. A saved session goes straight in (unless "Remember
/// me" was off); the journal starts loading at once, and the splash waits a
/// few seconds at most for it — after that, Home shows it loading.
Future<Widget> _whereNext() async {
  if (AuthService.session != null) {
    if (await AuthPrefs.remember()) {
      await AppStore.instance.load().timeout(
        const Duration(seconds: 4),
        onTimeout: () {},
      );
      return const AppShell();
    }
    await AuthService.signOut();
  }
  return await IntroPrefs.shouldShowWelcome()
      ? const WelcomeScreen()
      : const AuthScreen();
}
