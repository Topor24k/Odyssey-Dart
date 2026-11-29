import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_store.dart';
import '../data/models.dart';
import '../theme/odyssey_theme.dart';
import 'logo.dart';
import 'motion.dart';
import 'photo.dart';

// Formatting ─────────────────────────────────────────────────────────────

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String monthName(int month) => _months[month - 1];
String shortMonth(int month) => _months[month - 1].substring(0, 3);
String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];

/// "8:00 AM".
String timeLabel(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// "08:00".
String clockLabel(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "1h 15m", "45 min", "4 days".
String durationLabel(Duration d) {
  if (d.inDays >= 1) return '${d.inDays} ${d.inDays == 1 ? 'day' : 'days'}';
  if (d.inHours == 0) return '${d.inMinutes} min';
  final m = d.inMinutes % 60;
  return m == 0 ? '${d.inHours}h' : '${d.inHours}h ${m}m';
}

/// "Thu, 20 Nov".
String dayLabel(DateTime d) =>
    '${weekdayShort(d)}, ${d.day} ${shortMonth(d.month)}';

/// "NOV 20".
String stampLabel(DateTime d) =>
    '${shortMonth(d.month).toUpperCase()} ${d.day}';

/// "Today", "Tomorrow", "Yesterday", "In 9 days".
String relativeDay(DateTime d) {
  final days = DateUtils.dateOnly(d)
      .difference(DateUtils.dateOnly(DateTime.now()))
      .inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  if (days == -1) return 'Yesterday';
  if (days < 0) return '${-days} days ago';
  return 'In $days days';
}

/// "Just now", "3h", "Yesterday", "4d", "2w", or a date for older things.
String agoLabel(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays == 1) return 'Yesterday';
  if (d.inDays < 7) return '${d.inDays}d';
  if (d.inDays < 35) return '${d.inDays ~/ 7}w';
  return '${t.day} ${shortMonth(t.month)}';
}

/// For the middle of a sentence: "just now", "3h ago", "yesterday",
/// "4d ago", "on 19 Oct".
String agoPhrase(DateTime t) {
  final label = agoLabel(t);
  if (label == 'Just now') return 'just now';
  if (label == 'Yesterday') return 'yesterday';
  final d = DateTime.now().difference(t);
  return d.inDays < 35 ? '$label ago' : 'on $label';
}

/// "N 21.03° · E 105.85°".
String coordLabel(double lat, double lng, {int digits = 2}) =>
    '${lat >= 0 ? 'N' : 'S'} ${lat.abs().toStringAsFixed(digits)}° · '
    '${lng >= 0 ? 'E' : 'W'} ${lng.abs().toStringAsFixed(digits)}°';

// Brand ──────────────────────────────────────────────────────────────────

/// The Odyssey logo: the loop-and-home mark with the name beside it.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 24, this.color});

  /// Roughly the name's text size.
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      OdysseyLogo(height: size * 1.2, color: color);
}

// People ─────────────────────────────────────────────────────────────────

/// A person's profile picture, or their initials in their own tint.
class Avatar extends StatelessWidget {
  const Avatar(this.person, {super.key, this.size = 40, this.border});

  final Person person;
  final double size;

  /// Draws a ring around the avatar, e.g. to separate stacked avatars.
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final me = person.id == 'me';
    final photo = person.avatar;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: me ? AppColors.inkCard : person.tint,
        border: border == null
            ? null
            : Border.all(color: border!, width: size > 40 ? 3 : 2),
      ),
      child: photo != null
          ? ClipOval(
              child: PhotoImage(
                photo,
                width: size,
                background: me ? AppColors.inkCard : person.tint,
              ),
            )
          : Text(
              person.initials,
              style: OdysseyType.sans(
                size * 0.36,
                color: me ? AppColors.accent : Colors.white,
                weight: FontWeight.w600,
              ),
            ),
    );
  }
}

/// Overlapping avatars, e.g. who's coming along.
class AvatarStack extends StatelessWidget {
  const AvatarStack(this.people, {super.key, this.size = 26, this.max = 3});

  final List<Person> people;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(max).toList();
    final overlap = size * 0.34;
    return SizedBox(
      width: shown.isEmpty ? 0 : size + (shown.length - 1) * (size - overlap),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * (size - overlap),
              child: Avatar(shown[i], size: size, border: AppColors.surface),
            ),
        ],
      ),
    );
  }
}

// Small text pieces ─────────────────────────────────────────────────────

/// A short centred line for empty states and sign-offs.
class Musing extends StatelessWidget {
  const Musing(
    this.text, {
    super.key,
    this.align = TextAlign.center,
    this.size = 15,
  });

  final String text;
  final TextAlign align;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: align,
      style: OdysseyType.sans(size, color: AppColors.muted, height: 1.45),
    );
  }
}

/// A short rule that ends a page.
class OrnamentRule extends StatelessWidget {
  const OrnamentRule({super.key, this.width = 40});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 4,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

// Structure ──────────────────────────────────────────────────────────────

/// A round icon button. Plain, on a white disc, or on ink when [dark].
/// [badge] shows a small dot that pops in, e.g. new reminders.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.badge = false,
    this.size = 48,
    this.filled = true,
    this.dark = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool badge;
  final double size;
  final bool filled;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final box = size < 44 ? 44.0 : size;
    final fg = dark ? AppColors.onInkCard : AppColors.foreground;
    return Tooltip(
      message: tooltip,
      child: Press(
        child: Material(
          color: dark
              ? AppColors.inkCard
              : (filled ? AppColors.surface : Colors.transparent),
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: box,
              height: box,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, size: box >= 52 ? 24 : 20, color: fg),
                  if (badge)
                    Positioned(
                      top: box * 0.2,
                      right: box * 0.22,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.elasticOut,
                        builder: (context, t, child) =>
                            Transform.scale(scale: t, child: child),
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: dark
                                  ? AppColors.inkCard
                                  : AppColors.background,
                              width: 2,
                            ),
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
    );
  }
}

/// A big display title with one plain line under it, at the top of a page.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: OdysseyType.display(32, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: OdysseyType.sans(15, color: AppColors.muted),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// A section title, with a count or a "See all" link.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.onAction,
    this.trailingText,
    this.actionLabel = 'See all',
  });

  final String title;
  final VoidCallback? onAction;
  final String? trailingText;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: OdysseyType.display(20, weight: FontWeight.w700),
            ),
          ),
        ),
        if (trailingText != null && onAction == null)
          Text(
            trailingText!,
            style: OdysseyType.sans(13, color: AppColors.muted),
          ),
        if (onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.foreground,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trailingText == null
                      ? actionLabel
                      : '$actionLabel · $trailingText',
                  style: OdysseyType.sans(13, weight: FontWeight.w600),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
      ],
    );
  }
}

/// Filter pills. The active one fills lime; the others are outlined so
/// their edge is visible.
class Segmented extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: i == selected,
                child: Press(
                  child: AnimatedContainer(
                    duration: AppMotion.enter,
                    curve: AppMotion.ease,
                    decoration: ShapeDecoration(
                      color: i == selected
                          ? AppColors.accent
                          : AppColors.surface,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: i == selected
                              ? AppColors.accent
                              : AppColors.input,
                        ),
                      ),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          if (i == selected) return;
                          HapticFeedback.selectionClick();
                          onChanged(i);
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Center(
                              widthFactor: 1,
                              child: Text(
                                options[i],
                                style: OdysseyType.sans(
                                  15,
                                  color: i == selected
                                      ? AppColors.onAccent
                                      : AppColors.foreground,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A card: white on the mint canvas, 24px corners, a soft shadow. Sinks a
/// little when pressed.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.screen),
    this.color,
    this.onTap,
    this.radius = AppRadius.card,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? AppColors.surface;
    return Press(
      enabled: onTap != null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: fill == AppColors.surface ? AppShadow.e1 : null,
        ),
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: AppColors.isDark
                ? BorderSide(color: AppColors.border)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// A round tile holding an icon.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.size = 44,
    this.background,
    this.color,
  });

  final IconData icon;
  final double size;
  final Color? background;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? AppColors.surface2,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        size: size >= 52 ? 24 : 20,
        color: color ?? AppColors.foreground,
      ),
    );
  }
}

/// A thin rounded progress bar that eases to its value.
class ThinProgress extends StatelessWidget {
  const ThinProgress(
    this.value, {
    super.key,
    this.color,
    this.track,
    this.height = 6,
  });

  final double value;
  final Color? color;
  final Color? track;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: track ?? AppColors.surface2),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.clamp(0, 1)),
              duration: const Duration(milliseconds: 500),
              curve: AppMotion.ease,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                child: ColoredBox(color: color ?? AppColors.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small pill label, e.g. "Story" or a place.
class StatusPill extends StatelessWidget {
  const StatusPill(
    this.text, {
    super.key,
    this.dot,
    this.background,
    this.foreground,
    this.icon,
  });

  final String text;
  final Color? dot;
  final Color? background;
  final Color? foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? AppColors.foreground;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: background ?? AppColors.surface,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 14, color: fg)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dot ?? AppColors.success,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OdysseyType.sans(12, color: fg, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// A text field with its label always visible above it.
class SoftField extends StatelessWidget {
  const SoftField({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.minLines = 1,
    this.maxLines = 1,
    this.icon,
    this.onChanged,
    this.textCapitalization = TextCapitalization.sentences,
    this.errorText,
  });

  final TextEditingController controller;
  final String hint;
  final String? label;
  final int minLines;
  final int maxLines;
  final IconData? icon;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: OdysseyType.sans(
              13,
              color: AppColors.body,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: controller,
          minLines: minLines,
          maxLines: maxLines,
          onChanged: onChanged,
          textCapitalization: textCapitalization,
          style: OdysseyType.sans(17, height: 1.45),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: OdysseyType.sans(17, color: AppColors.muted),
            errorText: errorText,
            filled: true,
            fillColor: AppColors.surface,
            prefixIcon: icon == null
                ? null
                : Icon(icon, size: 20, color: AppColors.muted),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            enabledBorder: border(AppColors.input),
            focusedBorder: border(AppColors.foreground, 2),
            errorBorder: border(AppColors.danger),
            focusedErrorBorder: border(AppColors.danger, 2),
          ),
        ),
      ],
    );
  }
}

// Shared actions ─────────────────────────────────────────────────────────

/// Add → Requested → Friends.
class FriendButton extends StatelessWidget {
  const FriendButton(this.person, {super.key, this.compact = false});

  final Person person;

  /// A smaller pill for lists.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final status = store.statusOf(person.id);
        final (label, icon, dark) = switch (status) {
          FriendStatus.none => ('Add', Icons.person_add_alt_1_outlined, true),
          FriendStatus.requested => ('Requested', Icons.schedule, false),
          FriendStatus.incoming => ('Accept', Icons.how_to_reg_outlined, true),
          FriendStatus.friends => ('Friends', Icons.check, false),
        };
        return _PillAction(
          label: label,
          icon: icon,
          dark: dark,
          compact: compact,
          onTap: () {
            HapticFeedback.lightImpact();
            switch (status) {
              case FriendStatus.none:
                store.addFriend(person.id);
              case FriendStatus.incoming:
                store.addFriend(person.id);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('You and ${person.firstName} are friends.'),
                    ),
                  );
              case FriendStatus.requested:
                // Tapping again withdraws the request.
                store.removeFriend(person.id);
              case FriendStatus.friends:
                store.removeFriend(person.id);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('Removed ${person.firstName} as a friend.'),
                      action: SnackBarAction(
                        label: 'Undo',
                        textColor: AppColors.accent,
                        onPressed: () => store.addFriend(person.id),
                      ),
                    ),
                  );
            }
          },
        );
      },
    );
  }
}

class _PillAction extends StatelessWidget {
  const _PillAction({
    required this.label,
    required this.icon,
    required this.dark,
    required this.compact,
    required this.onTap,
  });

  final String label;
  final IconData icon;

  /// The call to action: lime with ink text.
  final bool dark;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.onAccent : AppColors.foreground;
    return Press(
      child: AnimatedSwitcher(
        duration: AppMotion.enter,
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: Tween(begin: 0.85, end: 1.0).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: Material(
          key: ValueKey(label),
          color: dark ? AppColors.accent : AppColors.surface2,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: fg),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: OdysseyType.sans(
                        13,
                        color: fg,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
