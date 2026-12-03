import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

import '../models/models.dart';
import 'auth_repository.dart';
import 'friends_repository.dart';
import 'profile_repository.dart';
import 'sharing_repository.dart';

enum AccountStatus {
  /// Checking whether someone is already signed in.
  loading,
  signedOut,

  /// Signed in, but hasn't picked a username yet.
  needsProfile,
  ready,

  /// Signed in, but the profile couldn't be loaded (offline, server error).
  /// [AccountSession.retry] tries again.
  loadFailed,
}

/// Who's signed in and their profile. The app listens to this to decide
/// between the welcome screen, onboarding and the app itself.
class AccountSession extends ChangeNotifier {
  AccountSession({
    required this.auth,
    required this.profiles,
    this.friendsFor,
    this.sharingFor,
    this.statsDb,
    this.practiceMode = false,
  }) {
    _sub = auth.authStateChanges().listen(_onAuthChanged);
  }

  final AuthRepository auth;
  final ProfileRepository profiles;

  /// Builds the real friends repository for a signed-in profile. Null
  /// (mock accounts) means screens keep using the mock friends.
  final FriendsRepository Function(UserProfile me)? friendsFor;

  /// Builds the saved sharing settings for a signed-in profile. Null (mock
  /// accounts) means settings stay in memory.
  final SharingRepository Function(UserProfile me)? sharingFor;

  /// Where daily stats are published and friends' are read. Null (mock
  /// accounts) means stats stay on the device and friends' are mock data.
  final FirebaseFirestore? statsDb;

  /// True when accounts are only kept on this device because Firebase isn't
  /// set up for the platform. The welcome and sign-in screens say so.
  final bool practiceMode;

  /// Real accounts with friends and stats in Firestore. Screens hide their
  /// sample data (families, heart rates, Fitbit) for these.
  bool get usesRealData => statsDb != null;

  FriendsRepository? _friends;
  SharingRepository? _sharing;

  /// The user's saved sharing settings once [status] is
  /// [AccountStatus.ready], or null when there's no backend (mock accounts).
  SharingRepository? get sharing => _sharing;

  /// Your real friends once [status] is [AccountStatus.ready], or null when
  /// there's no backend (mock accounts).
  FriendsRepository? get friends => _friends;
  late final StreamSubscription<AuthUser?> _sub;

  AccountStatus _status = AccountStatus.loading;
  AccountStatus get status => _status;

  AuthUser? _user;
  AuthUser? get user => _user;

  UserProfile? _profile;

  /// Set when [status] is [AccountStatus.ready].
  UserProfile? get profile => _profile;

  DailyGoals _goals = const DailyGoals();
  DailyGoals get goals => _goals;

  bool _deleteUnfinished = false;

  /// [deleteAccount] removed the data but not the login (e.g. Firebase
  /// wanted a fresh sign-in). Onboarding explains this and offers to try
  /// again. Cleared when someone else signs in or the user signs out.
  bool get deleteUnfinished => _deleteUnfinished;

  /// Bumped on every auth change so a slow profile load for an old user
  /// can't overwrite a newer one.
  var _generation = 0;
  var _disposed = false;

  Future<void> _onAuthChanged(AuthUser? user) async {
    final generation = ++_generation;
    if (user?.uid != _user?.uid) _deleteUnfinished = false;
    _user = user;
    if (user == null) {
      _profile = null;
      _friends = null;
      _sharing = null;
      _goals = const DailyGoals();
      _set(AccountStatus.signedOut);
      return;
    }
    final UserProfile? profile;
    final DailyGoals goals;
    try {
      profile = await profiles.profileFor(user.uid);
      goals = await profiles.goalsFor(user.uid);
    } on Exception catch (e) {
      if (generation != _generation || _disposed) return;
      // Only the kind of failure: the details could identify the user.
      debugPrint('Loading the profile failed: ${e.runtimeType}');
      _profile = null;
      _friends = null;
      _sharing = null;
      _goals = const DailyGoals();
      _set(AccountStatus.loadFailed);
      return;
    }
    if (generation != _generation || _disposed) return;
    _profile = profile;
    _friends = profile == null ? null : friendsFor?.call(profile);
    _sharing = profile == null ? null : sharingFor?.call(profile);
    _goals = goals;
    _set(profile == null ? AccountStatus.needsProfile : AccountStatus.ready);
    // Also fills in accounts made before emails were saved.
    if (profile != null) unawaited(_saveEmail(user));
  }

  /// Saves the sign-in email with the profile so friends can find you by
  /// it. A failure here shouldn't block the app, so it's only logged.
  Future<void> _saveEmail(AuthUser user) async {
    final email = user.email;
    if (email == null) return;
    try {
      await profiles.saveEmail(user.uid, email);
    } on Exception catch (e) {
      // Only the kind of failure: the details could identify the user.
      debugPrint('Saving the email failed: ${e.runtimeType}');
    }
  }

  /// Loads the signed-in user's profile again after
  /// [AccountStatus.loadFailed]. Shows [AccountStatus.loading] meanwhile.
  /// Does nothing in any other state.
  Future<void> retry() async {
    if (_status != AccountStatus.loadFailed) return;
    _set(AccountStatus.loading);
    await _onAuthChanged(_user);
  }

  void _set(AccountStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  /// Saves the onboarding answers and moves to [AccountStatus.ready].
  Future<void> completeOnboarding({
    required String displayName,
    required String username,
    required String avatarEmoji,
    required DailyGoals goals,
  }) async {
    final user = _user;
    if (user == null) throw StateError('Nobody is signed in');
    final profile = _profile = await profiles.createProfile(
      uid: user.uid,
      displayName: displayName,
      username: username,
      avatarEmoji: avatarEmoji,
      goals: goals,
    );
    _friends = friendsFor?.call(profile);
    _sharing = sharingFor?.call(profile);
    _goals = goals;
    _set(AccountStatus.ready);
    unawaited(_saveEmail(user));
  }

  Future<void> updateGoals(DailyGoals goals) async {
    final user = _user;
    if (user == null) return;
    await profiles.updateGoals(user.uid, goals);
    _goals = goals;
    notifyListeners();
  }

  Future<void> signOut() => auth.signOut();

  /// Deletes the user's data, then the account itself (App Store rule:
  /// apps with accounts must let people delete them in the app).
  ///
  /// Checks for a recent sign-in first, so a refused delete can't leave an
  /// account whose data is already gone.
  ///
  /// The data goes first because the security rules need the user signed
  /// in to delete it. If either step still fails (offline, or the server
  /// disagrees about the recent sign-in), the profile is loaded again
  /// before the error is rethrown, so the session never keeps showing a
  /// profile that no longer exists: it drops to
  /// [AccountStatus.needsProfile] if the data is gone, or
  /// [AccountStatus.loadFailed] if it can't tell.
  Future<void> deleteAccount() async {
    final user = _user;
    if (user == null) return;
    if (!auth.signedInRecently) {
      throw const AuthException(
        AuthException.requiresRecentLogin,
        'For safety, log out and back in, then try again.',
      );
    }
    try {
      await profiles.deleteProfile(user.uid);
      await auth.deleteAccount();
    } on Exception catch (e) {
      // Only the kind of failure: the details could identify the user.
      debugPrint('Deleting the account failed: ${e.runtimeType}');
      if (!_disposed && _user?.uid == user.uid) {
        await _onAuthChanged(_user);
        if (!_disposed && _status == AccountStatus.needsProfile) {
          _deleteUnfinished = true;
          notifyListeners();
        }
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}

/// Makes the [AccountSession] available below it. Screens that work
/// without an account (e.g. in tests) use [maybeOf].
class AccountScope extends InheritedNotifier<AccountSession> {
  const AccountScope({
    super.key,
    required AccountSession session,
    required super.child,
  }) : super(notifier: session);

  static AccountSession? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccountScope>()?.notifier;

  static AccountSession of(BuildContext context) {
    final session = maybeOf(context);
    assert(session != null, 'No AccountScope above this widget');
    return session!;
  }
}
