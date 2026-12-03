import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/friends_repository.dart';
import '../models/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/chunky.dart';
import '../widgets/friend_widgets.dart';
import 'add_friends/add_friends_controller.dart';

// ---------------------------------------------------------------------------
// FRIENDS — your code, add people, answer requests, manage your list
// ---------------------------------------------------------------------------

class AddFriendsScreen extends StatefulWidget {
  const AddFriendsScreen({super.key, required this.friends});

  final FriendsRepository friends;

  @override
  State<AddFriendsScreen> createState() => _AddFriendsScreenState();
}

class _AddFriendsScreenState extends State<AddFriendsScreen> {
  late final AddFriendsController _controller;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AddFriendsController(widget.friends, onMessage: _showMessage)
      ..reload();
  }

  @override
  void dispose() {
    _controller.dispose();
    _query.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _remove(UserProfile u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${u.displayName}?'),
        content: Text(
          "You'll stop seeing each other's stats. "
          "${u.displayName} won't be notified.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _controller.remove(u);
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$what copied 📋')));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => _buildScaffold(context),
  );

  Widget _buildScaffold(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = _controller;
    final me = c.me;

    return Scaffold(
      appBar: AppBar(title: const Text('Friends')),
      body: SafeArea(
        top: false,
        child: c.loadFailed && !c.loaded
            ? Center(
                child: ChunkyButton(
                  label: 'Retry',
                  icon: Icons.refresh,
                  expand: false,
                  onPressed: c.reload,
                ),
              )
            : me == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                children: [
                  // YOUR CODE
                  _MyCode(
                    me: me,
                    onCopyCode: () => _copy(me.friendCode, 'Friend code'),
                    onCopyLink: () =>
                        _copy(inviteLink(me.friendCode), 'Invite link'),
                  ),
                  const SizedBox(height: 24),

                  // ADD
                  Text('Add a friend', style: text.titleLarge),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('friend-search'),
                    controller: _query,
                    onChanged: c.search,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: 'Code, @username or invite link',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: AppColors.surfaceSunken,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  if (_query.text.trim().length >= 2) ...[
                    const SizedBox(height: 10),
                    if (c.results.isEmpty)
                      Text(
                        'No one found. Check the code and try again 🔍',
                        style: text.bodySmall,
                      )
                    else
                      for (final u in c.results) ...[
                        _PersonRow(
                          key: ValueKey('result-${u.id}'),
                          user: u,
                          trailing: _resultAction(u),
                        ),
                        const SizedBox(height: 8),
                      ],
                  ],
                  const SizedBox(height: 24),

                  // REQUESTS
                  if (c.incoming.isNotEmpty) ...[
                    Text('Requests', style: text.titleLarge),
                    const SizedBox(height: 10),
                    for (final r in c.incoming) ...[
                      _PersonRow(
                        key: ValueKey('incoming-${r.user.id}'),
                        user: r.user,
                        subtitle: 'wants to add you',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _SmallButton(
                              label: 'Decline',
                              secondary: true,
                              onTap: () => c.respond(r, accept: false),
                            ),
                            const SizedBox(width: 8),
                            _SmallButton(
                              label: 'Accept',
                              onTap: () => c.respond(r, accept: true),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 16),
                  ],
                  if (c.outgoing.isNotEmpty) ...[
                    Text('Sent', style: text.titleLarge),
                    const SizedBox(height: 10),
                    for (final r in c.outgoing) ...[
                      _PersonRow(
                        key: ValueKey('outgoing-${r.user.id}'),
                        user: r.user,
                        subtitle: 'waiting on them',
                        trailing: _SmallButton(
                          label: 'Cancel',
                          secondary: true,
                          onTap: () => c.cancel(r),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 16),
                  ],

                  // FRIENDS
                  Text(
                    'Your friends (${c.friends.length})',
                    style: text.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  if (c.friends.isEmpty)
                    Text(
                      'No friends yet. Share your code to get started 🚀',
                      style: text.bodySmall,
                    ),
                  for (final f in c.friends) ...[
                    _PersonRow(
                      key: ValueKey('friend-row-${f.id}'),
                      user: f,
                      trailing: _SmallButton(
                        label: 'Remove',
                        secondary: true,
                        onTap: () => _remove(f),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _resultAction(UserProfile u) {
    final busy = _controller.isBusy(u.id);
    return switch (_controller.relationTo(u)) {
      FriendRelation.friend => const _Tag('Friends ✓'),
      FriendRelation.sent => const _Tag('Requested'),
      FriendRelation.received => _SmallButton(
        label: 'Accept',
        onTap: busy ? null : () => _controller.acceptFrom(u),
      ),
      FriendRelation.none => _SmallButton(
        label: 'Add',
        onTap: busy ? null : () => _controller.add(u),
      ),
    };
  }
}

class _MyCode extends StatelessWidget {
  const _MyCode({
    required this.me,
    required this.onCopyCode,
    required this.onCopyLink,
  });

  final UserProfile me;
  final VoidCallback onCopyCode;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return ChunkyCard(
      color: AppColors.primaryTint,
      borderColor: AppColors.primary,
      edgeColor: AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your friend code', style: text.labelMedium),
          const SizedBox(height: 4),
          Text(
            me.friendCode,
            key: const ValueKey('my-code'),
            style: text.displayLarge?.copyWith(
              color: AppColors.primaryText,
              letterSpacing: 4,
            ),
          ),
          Text('or find me as @${me.username}', style: text.bodySmall),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ChunkyButton.secondary(
                  label: 'Copy code',
                  icon: Icons.copy_rounded,
                  onPressed: onCopyCode,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChunkyButton(
                  label: 'Invite link',
                  icon: Icons.link_rounded,
                  onPressed: onCopyLink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    super.key,
    required this.user,
    required this.trailing,
    this.subtitle,
  });

  final UserProfile user;
  final Widget trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return ChunkyCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          EmojiAvatar(emoji: user.avatarEmoji, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                Text(
                  subtitle ?? '@${user.username}',
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

/// A compact chunky button for rows.
class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onTap,
    this.secondary = false,
  });

  final String label;

  /// Null disables it.
  final VoidCallback? onTap;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: ChunkySurface(
        color: !enabled
            ? AppColors.border
            : (secondary ? AppColors.surface : AppColors.primary),
        edgeColor: !enabled
            ? AppColors.borderDark
            : (secondary ? AppColors.border : AppColors.primaryDark),
        borderColor: secondary && enabled ? AppColors.border : null,
        depth: 3,
        radius: AppRadius.chip,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        onTap: onTap,
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: !enabled
                ? AppColors.muted
                : (secondary ? AppColors.inkSoft : AppColors.onPrimary),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: AppColors.inkSoft),
      ),
    );
  }
}
