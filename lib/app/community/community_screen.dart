import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/motion.dart';
import '../../widgets/photo.dart';
import '../routes.dart';

/// Find wayfarers to travel with, add them, and see who's already in your
/// circle. Opened from the people button on Home.
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final _store = AppStore.instance;
  final _search = TextEditingController();
  int _tab = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    await _store.loadDirectory();
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Person p) {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${p.name} ${p.base} ${p.style} ${p.handle}'.toLowerCase().contains(
      q,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final friends = _store.friends;
        final requests = _store.friendRequests;
        final everyone = {
          for (final p in [..._store.directory, ...friends, ...requests])
            p.id: p,
        }.values.toList();
        final suggested = everyone
            .where((p) => _store.statusOf(p.id) == FriendStatus.none)
            .take(12)
            .toList();
        final listed = (_tab == 0 ? everyone : friends)
            .where(_matches)
            .toList();
        final searching = _search.text.trim().isNotEmpty;

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: RoundIconButton(
                              icon: Icons.arrow_back,
                              tooltip: 'Back',
                              size: 42,
                              onTap: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                          ScreenHeader(
                            title: 'Community',
                            subtitle: 'Find your people on the road.',
                            trailing: GestureDetector(
                              onTap: () => openProfile(context, _store.me),
                              child: Avatar(_store.me, size: 44),
                            ),
                          ),
                          const SizedBox(height: 18),
                          SoftField(
                            controller: _search,
                            hint: 'Search e.g. Juan, Cebu or island hopper',
                            icon: Icons.search,
                            textCapitalization: TextCapitalization.none,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 14),
                          Segmented(
                            options: [
                              'Discover',
                              'Friends (${friends.length})',
                            ],
                            selected: _tab,
                            onChanged: (i) => setState(() => _tab = i),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (requests.isNotEmpty && !searching) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                      child: SectionHeader(
                        'Friend requests',
                        trailingText: '${requests.length}',
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.separated(
                      itemCount: requests.length,
                      itemBuilder: (context, i) =>
                          _PersonRow(person: requests[i]),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                    ),
                  ),
                ],
                if (_tab == 0 && !searching && suggested.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                      child: SectionHeader(
                        'Fellow wayfarers',
                        trailingText: 'Suggested',
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 236,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: suggested.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, i) => Reveal(
                          index: i,
                          child: _SuggestionCard(person: suggested[i]),
                        ),
                      ),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                    child: SectionHeader(
                      searching
                          ? 'Results'
                          : (_tab == 0 ? 'All wayfarers' : 'Your friends'),
                      trailingText: '${listed.length}',
                    ),
                  ),
                ),
                if (listed.isEmpty && _loading)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else if (listed.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(30),
                      child: Center(
                        child: Musing(
                          searching
                              ? 'Nobody by that name…\nyet.'
                              : (_tab == 1
                                    ? 'No companions yet —\nthe road is long, say hello.'
                                    : 'No other travellers yet —\ninvite a friend to Odyssey.'),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.separated(
                      itemCount: listed.length,
                      itemBuilder: (context, i) => Reveal(
                        key: ValueKey('${listed[i].id}-$_tab'),
                        index: i,
                        child: _PersonRow(person: listed[i]),
                      ),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: MediaQuery.paddingOf(context).bottom + 32,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () => openProfile(context, person),
        child: Column(
          children: [
            SizedBox(
              height: 92,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: PhotoImage(person.cover)),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -26,
                    child: Center(
                      child: Avatar(person, size: 56, border: AppColors.card),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  Text(
                    person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OdysseyType.display(
                      18,
                      color: AppColors.ink,
                      weight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    person.mutuals > 0
                        ? '${person.mutuals} mutual friends'
                        : person.style,
                    style: OdysseyType.sans(11.5, color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  FriendButton(person, compact: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => openProfile(context, person),
      child: Row(
        children: [
          Avatar(person, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.display(
                    19,
                    color: AppColors.ink,
                    weight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${person.style} · ${person.base}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FriendButton(person, compact: true),
        ],
      ),
    );
  }
}
