import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/app_store.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/ui.dart';
import 'interactions.dart';

/// Why someone might report something. Plain words, most common first.
const _reasons = [
  'Spam or a scam',
  'Harassment or hate',
  'Nudity or sexual content',
  'Violence or dangerous acts',
  'False or misleading',
  'Something else',
];

/// Reports a story, plan, comment or person. Reports go to a table only
/// the app's owner can read (in the Supabase dashboard).
Future<void> showReportSheet(
  BuildContext context, {
  required ReportTarget target,
  required String id,
  required Person about,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: SafeArea(
        child: _ReportSheet(target: target, id: id, about: about),
      ),
    ),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.target,
    required this.id,
    required this.about,
  });

  final ReportTarget target;
  final String id;
  final Person about;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _details = TextEditingController();
  String? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  String get _what => switch (widget.target) {
    ReportTarget.story => 'this story',
    ReportTarget.plan => 'this plan',
    ReportTarget.comment => 'this comment',
    ReportTarget.person => widget.about.firstName,
  };

  Future<void> _send() async {
    if (_reason == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final store = AppStore.instance;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final details = _details.text.trim();
    try {
      await store.report(
        widget.target,
        widget.id,
        details.isEmpty ? _reason! : '$_reason — $details',
      );
      HapticFeedback.mediumImpact();
      navigator.pop();
      final person = widget.about;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Thanks for telling us. We\'ll take a look.'),
            action: person.id == 'me' || store.isBlocked(person.id)
                ? null
                : SnackBarAction(
                    label: 'Block ${person.firstName}',
                    textColor: AppColors.accent,
                    onPressed: () => store.block(person.id),
                  ),
          ),
        );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Not sent. ${AuthService.explain(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Report $_what',
            style: OdysseyType.display(24, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Reports are private. ${widget.about.id == 'me' ? '' : '${widget.about.firstName} won\'t know it was you.'}',
            style: OdysseyType.sans(15, color: AppColors.muted, height: 1.45),
          ),
          const SizedBox(height: AppSpace.m),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v),
            child: Column(
              children: [
                for (final r in _reasons)
                  RadioListTile<String>(
                    value: r,
                    contentPadding: EdgeInsets.zero,
                    title: Text(r, style: OdysseyType.sans(15)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s),
          SoftField(
            controller: _details,
            label: 'Anything else? (optional)',
            hint: 'What happened',
            minLines: 2,
            maxLines: 4,
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.m),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: OdysseyType.sans(13, color: AppColors.danger),
              ),
            ),
          ],
          const SizedBox(height: AppSpace.l),
          AppButton(
            label: 'Send report',
            disabledLabel: 'Choose a reason',
            loading: _busy,
            onPressed: _reason == null ? null : _send,
          ),
        ],
      ),
    );
  }
}

/// Asks, then blocks. Blocking hides everything from them and stops them
/// commenting on, reacting to or befriending you. They aren't told.
Future<void> confirmBlock(BuildContext context, Person person) async {
  final store = AppStore.instance;
  final ok = await confirmAction(
    context,
    title: 'Block ${person.firstName}?',
    body:
        'You won\'t see their stories, plans or comments, and they won\'t be '
        'able to comment on, react to or befriend you. They won\'t be told. '
        'You can unblock them from your profile.',
    action: 'Block',
  );
  if (!ok || !context.mounted) return;
  HapticFeedback.mediumImpact();
  store.block(person.id);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('${person.firstName} is blocked.'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: AppColors.accent,
          onPressed: () => store.unblock(person.id),
        ),
      ),
    );
}

/// The ⋯ menu on someone else's post: report it, or block who posted it.
Future<void> showPostMenu(BuildContext context, Shareable post) {
  final store = AppStore.instance;
  final author = store.person(post.authorId);
  final story = post is Story;
  return _menu(context, [
    _MenuItem(
      icon: Icons.flag_outlined,
      title: story ? 'Report story' : 'Report plan',
      subtitle: 'Tell us if it breaks the rules',
      onTap: () => showReportSheet(
        context,
        target: story ? ReportTarget.story : ReportTarget.plan,
        id: post.id,
        about: author,
      ),
    ),
    _MenuItem(
      icon: Icons.block_rounded,
      title: 'Block ${author.firstName}',
      subtitle: 'Hide everything from them',
      onTap: () => confirmBlock(context, author),
    ),
  ]);
}

/// The ⋯ menu on someone's profile.
Future<void> showPersonMenu(BuildContext context, Person person) {
  final store = AppStore.instance;
  final blocked = store.isBlocked(person.id);
  return _menu(context, [
    _MenuItem(
      icon: Icons.flag_outlined,
      title: 'Report ${person.firstName}',
      subtitle: 'For fake profiles, harassment or spam',
      onTap: () => showReportSheet(
        context,
        target: ReportTarget.person,
        id: person.id,
        about: person,
      ),
    ),
    _MenuItem(
      icon: blocked ? Icons.lock_open_rounded : Icons.block_rounded,
      title: blocked
          ? 'Unblock ${person.firstName}'
          : 'Block ${person.firstName}',
      subtitle: blocked ? 'See their posts again' : 'Hide everything from them',
      onTap: () =>
          blocked ? store.unblock(person.id) : confirmBlock(context, person),
    ),
  ]);
}

class _MenuItem {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

Future<void> _menu(BuildContext context, List<_MenuItem> items) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          0,
          AppSpace.screen,
          AppSpace.l,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in items)
              ListRow(
                icon: item.icon,
                title: item.title,
                subtitle: item.subtitle,
                onTap: () {
                  Navigator.of(sheet).pop();
                  item.onTap();
                },
              ),
          ],
        ),
      ),
    ),
  );
}

/// People you've blocked, each with Unblock.
Future<void> showBlockedPeople(BuildContext context) {
  final store = AppStore.instance;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final people = store.blocked;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screen,
              0,
              AppSpace.screen,
              AppSpace.l,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Blocked',
                  style: OdysseyType.display(24, weight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpace.s),
                if (people.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.l),
                    child: Text(
                      'No one. People you block show up here.',
                      style: OdysseyType.sans(15, color: AppColors.muted),
                    ),
                  ),
                for (final p in people)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Avatar(p, size: 40),
                        const SizedBox(width: AppSpace.m),
                        Expanded(
                          child: Text(
                            p.name,
                            style: OdysseyType.sans(
                              15,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => store.unblock(p.id),
                          child: const Text('Unblock'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Deleting your account: says what goes, asks you to type DELETE, then
/// does it. True once the account is gone.
Future<bool> showDeleteAccount(BuildContext context) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: const SafeArea(child: _DeleteAccountSheet()),
    ),
  );
  return done ?? false;
}

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  bool get _typed => _confirm.text.trim().toUpperCase() == 'DELETE';

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await AppStore.instance.deleteAccount();
      navigator.pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Not deleted. ${AuthService.explain(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Delete your account?',
            style: OdysseyType.display(24, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.s),
          Text(
            'This deletes your profile, stories, plans, schedule, photos, '
            'comments, reactions and friends — for good. It can\'t be undone.',
            style: OdysseyType.sans(15, color: AppColors.body, height: 1.45),
          ),
          const SizedBox(height: AppSpace.l),
          SoftField(
            controller: _confirm,
            label: 'Type DELETE to confirm',
            hint: 'DELETE',
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.m),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: OdysseyType.sans(13, color: AppColors.danger),
              ),
            ),
          ],
          const SizedBox(height: AppSpace.l),
          FilledButton(
            onPressed: _typed && !_busy ? _delete : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              shape: const StadiumBorder(),
            ),
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Delete my account',
                    style: OdysseyType.sans(
                      15,
                      color: Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(height: AppSpace.s),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('Keep my account'),
          ),
        ],
      ),
    );
  }
}
