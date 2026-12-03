part of '../circle_screen.dart';

// ---------------------------------------------------------------------------
// FRIENDS HOME — the Circle home for real accounts: you and your real friends
// with today's steps. No sample family, pulse map or heart rates.
// ---------------------------------------------------------------------------

/// You or one friend, as shown on the Circle home.
class _Person {
  const _Person({required this.user, required this.steps, this.snapshot});

  final UserProfile user;

  /// Today's steps, or null when they keep steps private.
  final int? steps;

  /// Null for you.
  final FriendSnapshot? snapshot;
}

class _FriendsHome extends StatefulWidget {
  const _FriendsHome({
    required this.services,
    required this.stepsGoal,
    required this.onOpenMyStats,
    required this.onOpenFriendsStats,
    required this.onInvite,
    required this.onOpenNotifications,
  });

  final AppServices services;

  /// Your own daily steps goal; the circle's goal is one per person.
  final int stepsGoal;
  final VoidCallback onOpenMyStats;
  final VoidCallback onOpenFriendsStats;
  final VoidCallback onInvite;
  final VoidCallback onOpenNotifications;

  @override
  State<_FriendsHome> createState() => _FriendsHomeState();
}

class _FriendsHomeState extends State<_FriendsHome> {
  late Future<List<_Person>> _people = _load();

  Future<List<_Person>> _load() async {
    final services = widget.services;
    final now = DateTime.now();
    final today = dateOnly(now);
    final (me, friends) = await (
      services.friends.currentUser(),
      services.friends.friends(),
    ).wait;
    final (mine, snapshots) = await (
      services.stats.dailyStats(me.id, from: today, to: today),
      Future.wait([
        for (final friend in friends)
          loadFriendSnapshot(
            friend,
            stats: services.stats,
            sharing: services.sharing,
            now: now,
          ),
      ]),
    ).wait;
    return [
      _Person(user: me, steps: mine.firstOrNull?.steps ?? 0),
      for (final s in snapshots)
        _Person(
          user: s.user,
          steps: s.hidden.contains(StatMetric.steps)
              ? null
              : s.today?.steps ?? 0,
          snapshot: s,
        ),
    ];
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _people = next);
    // Errors show in the FutureBuilder.
    await next.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _openFriend(UserProfile friend) async {
    final services = widget.services;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FriendDetailScreen(
          friend: friend,
          friends: services.friends,
          stats: services.stats,
          sharing: services.sharing,
        ),
      ),
    );
    // They may have been removed as a friend.
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: FutureBuilder<List<_Person>>(
          future: _people,
          builder: (context, snap) {
            final people = snap.data;
            final together = people == null
                ? 0
                : people.fold<int>(0, (sum, p) => sum + (p.steps ?? 0));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _FriendsHeader(onOpenNotifications: widget.onOpenNotifications),
                const SizedBox(height: 14),
                if (people != null) ...[
                  _TogetherToday(
                    steps: together,
                    goal: widget.stepsGoal * people.length,
                  ),
                  const SizedBox(height: 14),
                ],
                _CircleLink(
                  icon: Icons.sync_rounded,
                  label: 'My stats and health sync',
                  onTap: widget.onOpenMyStats,
                ),
                const SizedBox(height: 8),
                _CircleLink(
                  icon: Icons.group_rounded,
                  label: "Friends' stats",
                  onTap: widget.onOpenFriendsStats,
                ),
                const SizedBox(height: 8),
                _CircleLink(
                  key: const ValueKey('invite-people-button'),
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Invite people',
                  onTap: widget.onInvite,
                ),
                const SizedBox(height: 14),
                if (snap.hasError)
                  _LoadError(onRetry: _refresh)
                else if (people == null)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  _PersonRow(
                    person: people.first,
                    isYou: true,
                    onTap: widget.onOpenMyStats,
                  ),
                  if (people.length == 1) ...[
                    const SizedBox(height: 8),
                    _EmptyFamily(
                      name: 'your circle',
                      onInvite: widget.onInvite,
                    ),
                  ],
                  for (final friend in people.skip(1)) ...[
                    const SizedBox(height: 8),
                    _PersonRow(
                      person: friend,
                      onTap: () => _openFriend(friend.user),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FriendsHeader extends StatelessWidget {
  const _FriendsHeader({required this.onOpenNotifications});

  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Your circle',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: CircleColors.ink,
            ),
          ),
        ),
        Tooltip(
          message: 'Notifications',
          child: InkResponse(
            key: const ValueKey('notifications-button'),
            onTap: onOpenNotifications,
            radius: 26,
            child: SvgPicture.asset(
              '$circleAssets/notifications.svg',
              width: 44,
              height: 44,
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.onTap,
    this.isYou = false,
  });

  final _Person person;
  final VoidCallback onTap;
  final bool isYou;

  @override
  Widget build(BuildContext context) {
    final steps = person.steps;
    final streak = person.snapshot?.streak;
    final handle = '@${person.user.username}';
    return Material(
      color: CircleColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.primarySoft, width: _outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              EmojiAvatar(emoji: person.user.avatarEmoji),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isYou ? 'You' : person.user.displayName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: CircleColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      streak != null && streak > 0
                          ? '$handle · 🔥 $streak'
                          : handle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CircleColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                steps == null ? '🔒 steps' : '${formatNumber(steps)} steps',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          "Couldn't load your circle. Check your connection.",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: CircleColors.secondary,
          ),
        ),
        const SizedBox(height: 8),
        CirclePillButton(label: 'Try again', onPressed: onRetry),
      ],
    );
  }
}

/// The Nudges tab for real accounts, until nudges can be sent (#13).
class _NudgesComingSoon extends StatelessWidget {
  const _NudgesComingSoon({required this.onOpenFriendsStats});

  final VoidCallback onOpenFriendsStats;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CircleTitle(
            title: 'Send a nudge',
            subtitle: 'Cheer a friend on, or remind them to move.',
          ),
          const SizedBox(height: 24),
          const Text(
            '👋',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 48),
          ),
          const SizedBox(height: 12),
          const Text(
            'Nudges are coming soon',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: CircleColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            "For now, see who's ahead and cheer them on in person 👀",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: CircleColors.secondary,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: CirclePillButton(
              label: "See friends' stats",
              filled: true,
              onPressed: onOpenFriendsStats,
            ),
          ),
        ],
      ),
    );
  }
}
