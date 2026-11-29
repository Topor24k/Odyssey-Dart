import 'package:flutter/material.dart';

import '../data/backend.dart';
import '../theme/odyssey_theme.dart';
import '../widgets/kit.dart';

/// Privacy and the house rules, in plain words. Shown from sign up and
/// from your profile. Not legal advice: have it checked before a big
/// public launch, and put the same text on a web page for the app stores.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.screen,
          top + 8,
          AppSpace.screen,
          bottom + AppSpace.section,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: RoundIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(height: AppSpace.l),
          Text(
            'Privacy & terms',
            style: OdysseyType.display(32, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.s),
          Text(
            'The short version: your journal is yours. Here\'s what Odyssey '
            'keeps, who sees it, and the few rules for sharing.',
            style: OdysseyType.sans(15, color: AppColors.body, height: 1.5),
          ),
          const _Section('What we keep', [
            'Your email and password, to sign you in. Passwords are stored '
                'scrambled (hashed) — no one can read them, including us.',
            'Your profile: name, photo, cover, location, travel style and bio '
                '— only what you type in.',
            'What you make: stories, plans, schedule, photos, comments, '
                'reactions, saves, friends and blocks.',
            'Reminder settings and light or dark mode stay on your phone.',
          ]),
          const _Section('Your photos', [
            'Before a photo leaves your phone, Odyssey removes its hidden '
                'details — where it was taken, when, and which phone took it.',
            'Photos are stored online and can be opened by anyone with their '
                'link. The links are long and random, but don\'t upload '
                'anything you wouldn\'t want shared.',
          ]),
          const _Section('Who sees what', [
            'Signed-in travellers can see your profile, published stories, '
                'posted plans, and comments and reactions on them.',
            'Drafts and unposted plans are only for you and the friends you '
                'add to them. Your schedule is only for you and the friends '
                'you invite.',
            'Only friends can be added as co-writers, companions or guests.',
            'Your email is never shown to other people.',
          ]),
          const _Section('Where it lives', [
            'Everything is stored with Supabase, a database service, over an '
                'encrypted connection. We don\'t sell your data or show ads.',
          ]),
          const _Section('Staying safe', [
            'Report any story, plan, comment or person from its ⋯ menu. '
                'Reports are private.',
            'Block someone and you won\'t see them; they can\'t comment on, '
                'react to or befriend you. They aren\'t told.',
          ]),
          const _Section('The rules', [
            'Post only what you have the right to share, and nothing illegal, '
                'hateful, harassing, sexual or violent.',
            'Don\'t pretend to be someone else, or spam.',
            'Accounts or posts that break these rules may be removed.',
          ]),
          const _Section('Leaving', [
            'Profile → Delete account removes your account and everything in '
                'it, photos included, for good.',
          ]),
          if (Backend.supportEmail.isNotEmpty)
            _Section('Questions', ['Write to ${Backend.supportEmail}.']),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.points);

  final String title;
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: OdysseyType.display(20, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: AppSpace.s),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 10),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.foreground,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      p,
                      style: OdysseyType.sans(
                        15,
                        color: AppColors.body,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
