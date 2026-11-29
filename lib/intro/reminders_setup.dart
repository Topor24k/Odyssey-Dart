import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_shell.dart';
import '../app/community/reminder_settings.dart';
import '../data/app_store.dart';
import '../data/intro_prefs.dart';
import '../theme/odyssey_theme.dart';
import '../widgets/kit.dart';
import '../widgets/logo.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'splash_screen.dart';

/// Straight after signing up: choose which nudges to get, then into the
/// journal. They start on, and can be changed later in your profile.
class RemindersSetupScreen extends StatefulWidget {
  const RemindersSetupScreen({super.key, required this.name});

  final String name;

  @override
  State<RemindersSetupScreen> createState() => _RemindersSetupScreenState();
}

class _RemindersSetupScreenState extends State<RemindersSetupScreen> {
  final _store = AppStore.instance;
  late ReminderSettings _value = _store.reminders.value;

  void _finish() {
    HapticFeedback.mediumImpact();
    _store.setReminders(_value);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (context, _, _) => const AppShell(),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.name.trim().split(' ').first;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pageBars(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 32),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: LogoMark(size: 48),
                      ),
                      const SizedBox(height: 28),
                      Reveal(
                        child: Text(
                          first.isEmpty ? 'Welcome.' : 'Welcome, $first.',
                          style: OdysseyType.display(
                            32,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Reveal(
                        index: 1,
                        child: Text(
                          'One last thing: Odyssey can nudge you to write '
                          'things up while they\'re fresh. They start on — '
                          'change them now, or any time in your profile.',
                          style: OdysseyType.sans(
                            15,
                            color: AppColors.body,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Reveal(
                        index: 2,
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                          child: ReminderToggles(
                            value: _value,
                            onChanged: (v) => setState(() => _value = v),
                          ),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 24),
                      Reveal(
                        index: 3,
                        child: AppButton(
                          label: 'Start my journal',
                          onPressed: _finish,
                        ),
                      ),
                      const SizedBox(height: 16),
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
