import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/intro_prefs.dart';
import '../../theme/odyssey_theme.dart';

/// The three reminders, each with a plain description of when it appears.
class ReminderToggles extends StatelessWidget {
  const ReminderToggles({
    super.key,
    required this.value,
    required this.onChanged,
    this.light = false,
  });

  final ReminderSettings value;
  final ValueChanged<ReminderSettings> onChanged;

  /// White text, for use over a photo.
  final bool light;

  @override
  Widget build(BuildContext context) {
    Widget toggle(String title, String body, bool on, ValueChanged<bool> set) =>
        MergeSemantics(
          child: SwitchListTile(
            value: on,
            onChanged: set,
            contentPadding: EdgeInsets.zero,
            title: Text(
              title,
              style: OdysseyType.sans(
                15,
                color: light ? Colors.white : AppColors.ink,
                weight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              body,
              style: OdysseyType.sans(
                13,
                color: light ? Colors.white70 : AppColors.muted,
                height: 1.35,
              ),
            ),
          ),
        );
    return Column(
      children: [
        toggle(
          'After each travel day',
          'A nudge to write the day up while it\'s fresh.',
          value.afterEachDay,
          (v) => onChanged(value.copyWith(afterEachDay: v)),
        ),
        toggle(
          'When a trip ends',
          'A nudge to post your plan once you\'re back.',
          value.whenTripEnds,
          (v) => onChanged(value.copyWith(whenTripEnds: v)),
        ),
        toggle(
          'Unfinished drafts',
          'A nudge when a story is waiting to be published.',
          value.drafts,
          (v) => onChanged(value.copyWith(drafts: v)),
        ),
      ],
    );
  }
}

/// Reminder settings, from your profile.
Future<void> showReminderSettings(BuildContext context) {
  final store = AppStore.instance;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ValueListenableBuilder(
      valueListenable: store.reminders,
      builder: (context, value, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reminders',
                style: OdysseyType.display(
                  26,
                  color: AppColors.ink,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'They appear at the top of Home. Saved on this phone.',
                style: OdysseyType.sans(14, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              ReminderToggles(value: value, onChanged: store.setReminders),
            ],
          ),
        ),
      ),
    ),
  );
}
