import 'package:flutter/foundation.dart';

import '../../data/friends_repository.dart';
import '../../models/models.dart';

/// Where someone stands with you, which decides their button.
enum FriendRelation { none, friend, sent, received }

/// A pending request together with the person on the other end.
class FriendRequest {
  const FriendRequest(this.friendship, this.user);

  final Friendship friendship;
  final UserProfile user;
}

/// Loading, searching and acting on friends for the Friends screen.
///
/// Results that arrive after [dispose] are dropped.
class AddFriendsController extends ChangeNotifier {
  AddFriendsController(this._repo, {required this.onMessage});

  final FriendsRepository _repo;

  /// Called with a short message to show the user once an action or a
  /// failed search finishes.
  final void Function(String message) onMessage;

  UserProfile? _me;
  List<UserProfile> _friends = const [];
  List<FriendRequest> _incoming = const [];
  List<FriendRequest> _outgoing = const [];
  bool _loaded = false;
  bool _loadFailed = false;

  List<UserProfile> _results = const [];
  String _query = '';
  int _searchToken = 0;

  /// Users with an action in flight, so buttons can't be double-tapped.
  final _busy = <String>{};

  bool _disposed = false;

  UserProfile? get me => _me;
  List<UserProfile> get friends => _friends;
  List<FriendRequest> get incoming => _incoming;
  List<FriendRequest> get outgoing => _outgoing;
  bool get loaded => _loaded;
  bool get loadFailed => _loadFailed;
  List<UserProfile> get results => _results;

  bool isBusy(String userId) => _busy.contains(userId);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _update(VoidCallback change) {
    change();
    notifyListeners();
  }

  Future<void> reload() async {
    try {
      final me = await _repo.currentUser();
      final friends = await _repo.friends();
      final incoming = await _withUsers(await _repo.incomingRequests(), me);
      final outgoing = await _withUsers(await _repo.outgoingRequests(), me);
      if (_disposed) return;
      _update(() {
        _me = me;
        _friends = friends;
        _incoming = incoming;
        _outgoing = outgoing;
        _loaded = true;
        _loadFailed = false;
      });
    } on Exception {
      if (!_disposed) _update(() => _loadFailed = true);
    }
  }

  Future<List<FriendRequest>> _withUsers(
    List<Friendship> list,
    UserProfile me,
  ) async {
    final out = <FriendRequest>[];
    for (final f in list) {
      final user = await _repo.userById(f.otherUserId(me.id));
      if (user != null) out.add(FriendRequest(f, user));
    }
    return out;
  }

  /// A friend code or invite link finds that one person; anything else
  /// searches usernames and names.
  Future<void> search(String input) async {
    _query = input;
    final token = ++_searchToken;
    final code = friendCodeFrom(input);
    final UserProfile? byCode;
    final List<UserProfile> byName;
    try {
      byCode = code == null ? null : await _repo.findByFriendCode(code);
      byName = await _repo.searchUsers(input);
    } on Exception catch (e) {
      debugPrint('Friend search failed: ${e.runtimeType}');
      if (_disposed || token != _searchToken) return;
      _update(() => _results = const []);
      onMessage("Couldn't search right now. Check your connection.");
      return;
    }
    if (_disposed || token != _searchToken) return;
    final me = _me?.id;
    _update(() {
      _results = [
        if (byCode != null && byCode.id != me) byCode,
        ...byName.where((u) => u.id != byCode?.id),
      ];
    });
  }

  FriendRelation relationTo(UserProfile user) {
    if (_friends.any((f) => f.id == user.id)) return FriendRelation.friend;
    if (_outgoing.any((r) => r.user.id == user.id)) return FriendRelation.sent;
    if (_incoming.any((r) => r.user.id == user.id)) {
      return FriendRelation.received;
    }
    return FriendRelation.none;
  }

  Future<void> add(UserProfile u) => _act(
    u,
    () => _repo.sendRequest(u.id),
    'Request sent to ${u.displayName} 👋',
  );

  Future<void> respond(FriendRequest r, {required bool accept}) => _act(
    r.user,
    () => _repo.respondToRequest(r.friendship.id, accept: accept),
    accept
        ? 'You and ${r.user.displayName} are friends now 🎉'
        : 'Request from ${r.user.displayName} declined',
  );

  /// Accepts the incoming request from [u], which must have sent one.
  Future<void> acceptFrom(UserProfile u) =>
      respond(_incoming.firstWhere((r) => r.user.id == u.id), accept: true);

  Future<void> cancel(FriendRequest r) => _act(
    r.user,
    () => _repo.cancelRequest(r.friendship.id),
    'Request to ${r.user.displayName} canceled',
  );

  Future<void> remove(UserProfile u) => _act(
    u,
    () => _repo.removeFriend(u.id),
    '${u.displayName} removed from your friends',
  );

  /// Runs [action] for [user], then refreshes and says how it went.
  Future<void> _act(
    UserProfile user,
    Future<void> Function() action,
    String done,
  ) async {
    if (_busy.contains(user.id)) return;
    _update(() => _busy.add(user.id));
    String message = done;
    try {
      await action();
    } on FriendRequestException catch (e) {
      message = e.message;
    } on Exception catch (e) {
      // Offline, timeout or permission denied: never leave buttons stuck.
      debugPrint('Friend action failed: ${e.runtimeType}');
      message = "That didn't go through. Check your connection and try again.";
    }
    try {
      await reload();
      if (!_disposed && _query.isNotEmpty) await search(_query);
    } finally {
      if (!_disposed) _update(() => _busy.remove(user.id));
    }
    if (!_disposed) onMessage(message);
  }
}
