import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../auth/auth_screen.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../theme/theme_host.dart';
import '../../widgets/kit.dart';
import '../../widgets/photo.dart';
import '../../widgets/ui.dart';
import '../routes.dart';
import '../../intro/welcome_screen.dart';
import '../shared/interactions.dart';
import '../shared/safety.dart';
import 'reminder_settings.dart';

/// A traveller's profile — or yours, with your settings grouped below.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.person});

  final Person person;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _store = AppStore.instance;
  final _themeSwitch = GlobalKey();
  int _tab = 0;

  bool get _isMe => widget.person.id == 'me';

  void _setDark(bool value) {
    final box = _themeSwitch.currentContext?.findRenderObject() as RenderBox?;
    final from = box?.localToGlobal(box.size.center(Offset.zero));
    ThemeHost.of(context).setDark(value, from: from);
  }

  Future<void> _signOut() async {
    final ok = await confirmAction(
      context,
      title: 'Sign out?',
      body:
          "You can sign back in any time. Everything you've saved stays in "
          'your account.',
      action: 'Sign out',
    );
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    // Let anything still saving finish first, briefly.
    await _store.flush().timeout(
      const Duration(seconds: 3),
      onTimeout: () => [],
    );
    await _store.signOut();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  Future<void> _deleteAccount() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await showDeleteAccount(context)) return;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Your account and everything in it is gone.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final person = _isMe ? _store.me : widget.person;
          final stories = _store.publishedStories
              .where((s) => s.writerIds.contains(person.id))
              .toList();
          final plans = (_isMe ? _store.myPlans : _store.postedPlans)
              .where((p) => p.authorId == person.id)
              .toList();
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Cover(person: person)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  AppSpace.m,
                  AppSpace.screen,
                  0,
                ),
                sliver: SliverList.list(
                  children: [
                    Text(
                      person.name,
                      style: OdysseyType.display(32, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      [
                        person.handle,
                        if (person.base.isNotEmpty) person.base,
                      ].join(' · '),
                      style: OdysseyType.sans(15, color: AppColors.muted),
                    ),
                    if (person.bio.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.m),
                      Text(
                        person.bio,
                        style: OdysseyType.sans(
                          15,
                          color: AppColors.body,
                          height: 1.5,
                        ),
                      ),
                    ] else if (_isMe) ...[
                      const SizedBox(height: AppSpace.m),
                      Text(
                        'Add a line about how you travel in Edit profile.',
                        style: OdysseyType.sans(15, color: AppColors.muted),
                      ),
                    ],
                    const SizedBox(height: AppSpace.l),
                    if (!_isMe && _store.isBlocked(person.id))
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'You\'ve blocked ${person.firstName}.',
                              style: OdysseyType.sans(
                                15,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _store.unblock(person.id),
                            child: const Text('Unblock'),
                          ),
                        ],
                      )
                    else if (!_isMe)
                      Row(
                        children: [
                          FriendButton(person),
                          const SizedBox(width: AppSpace.s),
                          IconButton(
                            onPressed: () => showPersonMenu(context, person),
                            tooltip: 'More: report or block',
                            icon: const Icon(Icons.more_horiz_rounded),
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              if (_isMe)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    0,
                    AppSpace.screen,
                    0,
                  ),
                  sliver: SliverList.list(
                    children: [
                      _Group(
                        title: 'Your travels',
                        rows: [
                          _Row(
                            icon: Icons.auto_stories_outlined,
                            label: 'Stories',
                            value: '${stories.length} published',
                            onTap: () => openStories(context),
                          ),
                          _Row(
                            icon: Icons.route_outlined,
                            label: 'Plans',
                            value: '${plans.length}',
                            onTap: () => openPlans(context),
                          ),
                          _Row(
                            icon: Icons.insights_rounded,
                            label: 'Insights',
                            onTap: () => openInsights(context),
                          ),
                        ],
                      ),
                      _Group(
                        title: 'Preferences',
                        rows: [
                          _Row(
                            icon: Icons.dark_mode_outlined,
                            label: 'Dark mode',
                            trailing: KeyedSubtree(
                              key: _themeSwitch,
                              child: SpringSwitch(
                                value: AppColors.isDark,
                                onChanged: _setDark,
                              ),
                            ),
                            onTap: () => _setDark(!AppColors.isDark),
                          ),
                          _Row(
                            icon: Icons.notifications_none_rounded,
                            label: 'Reminders',
                            value: _reminderSummary(),
                            onTap: () => showReminderSettings(context),
                          ),
                        ],
                      ),
                      _Group(
                        title: 'Account',
                        rows: [
                          _Row(
                            icon: Icons.edit_outlined,
                            label: 'Edit profile',
                            value: 'Photo, name, email, password',
                            onTap: () => openEditProfile(context),
                          ),
                          _Row(
                            icon: Icons.block_rounded,
                            label: 'Blocked people',
                            value: _store.blocked.isEmpty
                                ? 'None'
                                : '${_store.blocked.length}',
                            onTap: () => showBlockedPeople(context),
                          ),
                          _Row(
                            icon: Icons.shield_outlined,
                            label: 'Privacy & terms',
                            onTap: () => openLegal(context),
                          ),
                          _Row(
                            icon: Icons.logout_rounded,
                            label: 'Sign out',
                            danger: true,
                            onTap: _signOut,
                          ),
                          _Row(
                            icon: Icons.delete_forever_outlined,
                            label: 'Delete account',
                            danger: true,
                            onTap: _deleteAccount,
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    AppSpace.s,
                    AppSpace.screen,
                    AppSpace.l,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: SegmentedControl(
                      options: [
                        'Stories · ${stories.length}',
                        'Plans · ${plans.length}',
                      ],
                      selected: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                  ),
                ),
                if ((_tab == 0 ? stories.length : plans.length) == 0)
                  const SliverToBoxAdapter(
                    child: EmptyState(
                      art: LineArt.book,
                      title: 'Nothing here yet',
                      body: 'When they post, it will show up here.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.screen,
                    ),
                    sliver: SliverList.separated(
                      itemCount: _tab == 0 ? stories.length : plans.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpace.m),
                      itemBuilder: (context, i) => _tab == 0
                          ? _WorkTile(
                              photo: stories[i].cover,
                              title: stories[i].title,
                              subtitle:
                                  '${stories[i].place} · ${stories[i].readMinutes} min read',
                              onTap: () => openStory(context, stories[i].id),
                            )
                          : _WorkTile(
                              photo: plans[i].cover,
                              title: plans[i].title,
                              subtitle:
                                  '${plans[i].days.length} days · ${plans[i].stops.length} stops',
                              onTap: () => openPlan(context, plans[i].id),
                            ),
                    ),
                  ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(
                  height:
                      MediaQuery.paddingOf(context).bottom + AppSpace.section,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _reminderSummary() {
    final r = _store.reminders.value;
    final on = [
      r.afterEachDay,
      r.whenTripEnds,
      r.drafts,
    ].where((v) => v).length;
    return on == 0 ? 'Off' : '$on on';
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: 184 + top + 44,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 184 + top,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(AppRadius.hero),
              ),
              child: PhotoImage(person.cover),
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            child: RoundIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          Positioned(
            left: AppSpace.screen,
            bottom: 0,
            child: person.id == 'me'
                ? Semantics(
                    button: true,
                    label: 'Change profile photo',
                    child: GestureDetector(
                      onTap: () => openEditProfile(context),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Avatar(
                            person,
                            size: 88,
                            border: AppColors.background,
                          ),
                          Positioned(
                            right: -2,
                            bottom: 2,
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.background,
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                Icons.photo_camera_rounded,
                                size: 15,
                                color: AppColors.onAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Avatar(person, size: 88, border: AppColors.background),
          ),
        ],
      ),
    );
  }
}

/// A titled group of settings rows on one card.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: AppSpace.s),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: OdysseyType.sans(
                  13,
                  color: AppColors.muted,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.l,
              vertical: 4,
            ),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  rows[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? value;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? AppColors.danger : AppColors.foreground;
    return MergeSemantics(
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Text(
                  label,
                  style: OdysseyType.sans(
                    15,
                    color: fg,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
              if (trailing != null)
                trailing!
              else if (!danger)
                Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkTile extends StatelessWidget {
  const _WorkTile({
    required this.photo,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final Photo photo;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.m),
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: SizedBox(
              width: 64,
              height: 64,
              child: PhotoImage(photo, width: 64),
            ),
          ),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(15, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }
}
