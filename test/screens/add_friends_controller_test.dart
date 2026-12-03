import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:life360/data/mock_data.dart';
import 'package:life360/data/mock_friends_repository.dart';
import 'package:life360/models/models.dart';
import 'package:life360/screens/add_friends/add_friends_controller.dart';

/// Fails like an offline Firestore, or holds calls open, while flags are set.
class _ControlledFriends extends MockFriendsRepository {
  _ControlledFriends({super.clock});

  var failCurrentUser = false;
  var failSend = false;
  var failSearch = false;
  Completer<void>? sendGate;
  Completer<List<UserProfile>>? searchGate;

  static final _offline = FirebaseException(
    plugin: 'cloud_firestore',
    code: 'unavailable',
  );

  var sendCalls = 0;

  @override
  Future<UserProfile> currentUser() =>
      failCurrentUser ? Future.error(_offline) : super.currentUser();

  @override
  Future<Friendship> sendRequest(String userId) async {
    sendCalls++;
    await sendGate?.future;
    if (failSend) throw _offline;
    return super.sendRequest(userId);
  }

  @override
  Future<List<UserProfile>> searchUsers(String query) {
    if (failSearch) return Future.error(_offline);
    final gate = searchGate;
    if (gate != null) return gate.future;
    return super.searchUsers(query);
  }

  @override
  Future<UserProfile?> findByFriendCode(String code) =>
      failSearch ? Future.error(_offline) : super.findByFriendCode(code);
}

void main() {
  DateTime clock() => DateTime(2026, 3, 11, 12);
  late _ControlledFriends repo;
  late List<String> messages;
  late AddFriendsController controller;

  setUp(() {
    repo = _ControlledFriends(clock: clock);
    messages = [];
    controller = AddFriendsController(repo, onMessage: messages.add);
  });

  tearDown(() => controller.dispose());

  Future<UserProfile> user(String id) async => (await repo.userById(id))!;

  test('reload fills me, friends and requests with their users', () async {
    expect(controller.loaded, isFalse);
    await controller.reload();

    expect(controller.loaded, isTrue);
    expect(controller.loadFailed, isFalse);
    expect(controller.me?.id, mockMe.id);
    expect(controller.friends, hasLength(5));
    expect(controller.incoming.map((r) => r.user.id), ['u_fin']);
    expect(controller.outgoing, isEmpty);
  });

  test('a failed first load flags loadFailed, a retry clears it', () async {
    repo.failCurrentUser = true;
    await controller.reload();
    expect(controller.loadFailed, isTrue);
    expect(controller.loaded, isFalse);

    repo.failCurrentUser = false;
    await controller.reload();
    expect(controller.loadFailed, isFalse);
    expect(controller.loaded, isTrue);
  });

  test('search by friend code finds that person, by link too', () async {
    await controller.reload();

    await controller.search('gia999');
    expect(controller.results.map((u) => u.id), ['u_gia']);

    await controller.search(inviteLink('GIA999'));
    expect(controller.results.map((u) => u.id), ['u_gia']);
  });

  test('search by name lists matches and never includes you', () async {
    await controller.reload();

    await controller.search('@alex');
    expect(controller.results.map((u) => u.id), ['u_alex']);

    await controller.search(mockMe.friendCode);
    expect(controller.results.map((u) => u.id), isNot(contains(mockMe.id)));
  });

  test('a failed search clears results and says so', () async {
    await controller.reload();
    await controller.search('@alex');
    expect(controller.results, isNotEmpty);

    repo.failSearch = true;
    await controller.search('@alex');
    expect(controller.results, isEmpty);
    expect(messages, ["Couldn't search right now. Check your connection."]);
  });

  test('an older search finishing late is dropped', () async {
    await controller.reload();
    final slow = Completer<List<UserProfile>>();
    repo.searchGate = slow;
    final first = controller.search('zz');
    repo.searchGate = null;
    await controller.search('@alex');
    expect(controller.results.map((u) => u.id), ['u_alex']);

    slow.complete([await user('u_gia')]);
    await first;
    expect(controller.results.map((u) => u.id), ['u_alex']);
  });

  test('relationTo tells friends, requests and strangers apart', () async {
    await controller.reload();
    expect(controller.relationTo(await user('u_alex')), FriendRelation.friend);
    expect(controller.relationTo(await user('u_fin')), FriendRelation.received);
    expect(controller.relationTo(await user('u_gia')), FriendRelation.none);

    await controller.add(await user('u_gia'));
    expect(controller.relationTo(await user('u_gia')), FriendRelation.sent);
  });

  test('add sends the request, refreshes and says so', () async {
    await controller.reload();
    await controller.add(await user('u_gia'));

    expect(messages, ['Request sent to Gia 👋']);
    expect(controller.outgoing.map((r) => r.user.id), ['u_gia']);
    expect(controller.isBusy('u_gia'), isFalse);
  });

  test('add refreshes the search that is showing', () async {
    await controller.reload();
    await controller.search('gia999');
    final gia = controller.results.single;
    await controller.add(gia);

    expect(controller.results.map((u) => u.id), ['u_gia']);
    expect(controller.relationTo(gia), FriendRelation.sent);
  });

  test('accept moves a request into friends', () async {
    await controller.reload();
    await controller.respond(controller.incoming.single, accept: true);

    expect(messages, ['You and Fin are friends now 🎉']);
    expect(controller.incoming, isEmpty);
    expect(controller.friends.map((f) => f.id), contains('u_fin'));
  });

  test('acceptFrom answers the incoming request from that user', () async {
    await controller.reload();
    await controller.acceptFrom(await user('u_fin'));

    expect(controller.friends.map((f) => f.id), contains('u_fin'));
  });

  test('decline drops the request without adding a friend', () async {
    await controller.reload();
    await controller.respond(controller.incoming.single, accept: false);

    expect(messages, ['Request from Fin declined']);
    expect(controller.incoming, isEmpty);
    expect(controller.friends.map((f) => f.id), isNot(contains('u_fin')));
  });

  test('cancel withdraws a sent request', () async {
    await controller.reload();
    await controller.add(await user('u_gia'));
    await controller.cancel(controller.outgoing.single);

    expect(messages.last, 'Request to Gia canceled');
    expect(controller.outgoing, isEmpty);
  });

  test('remove ends a friendship', () async {
    await controller.reload();
    await controller.remove(await user('u_alex'));

    expect(messages, ['Alex removed from your friends']);
    expect(controller.friends.map((f) => f.id), isNot(contains('u_alex')));
  });

  test('a rule error shows its own message', () async {
    await controller.reload();
    await controller.add(await user('u_alex'));

    expect(messages, hasLength(1));
    expect(messages.single, isNot(startsWith('Request sent')));
    expect(controller.isBusy('u_alex'), isFalse);
  });

  test('a network error frees the user and says so', () async {
    await controller.reload();
    repo.failSend = true;
    await controller.add(await user('u_gia'));

    expect(messages, [
      "That didn't go through. Check your connection and try again.",
    ]);
    expect(controller.isBusy('u_gia'), isFalse);
    expect(controller.outgoing, isEmpty);

    repo.failSend = false;
    await controller.add(await user('u_gia'));
    expect(messages.last, 'Request sent to Gia 👋');
  });

  test('a second tap while busy is ignored', () async {
    await controller.reload();
    final gia = await user('u_gia');
    repo.sendGate = Completer<void>();

    final first = controller.add(gia);
    await Future<void>.delayed(Duration.zero);
    expect(controller.isBusy('u_gia'), isTrue);
    await controller.add(gia);
    expect(repo.sendCalls, 1);

    repo.sendGate!.complete();
    await first;
    expect(controller.isBusy('u_gia'), isFalse);
    expect(messages, ['Request sent to Gia 👋']);
  });

  test('listeners hear busy and result changes', () async {
    await controller.reload();
    var calls = 0;
    controller.addListener(() => calls++);
    await controller.add(await user('u_gia'));
    expect(calls, greaterThanOrEqualTo(3)); // busy on, reload, busy off
  });

  test('work finishing after dispose does nothing', () async {
    final late = AddFriendsController(repo, onMessage: messages.add);
    await late.reload();
    final gia = await user('u_gia');
    repo.sendGate = Completer<void>();

    final pending = late.add(gia);
    await Future<void>.delayed(Duration.zero);
    late.dispose();
    repo.sendGate!.complete();
    await pending;

    expect(messages, isEmpty);
  });

  test('a load finishing after dispose does nothing', () async {
    final late = AddFriendsController(repo, onMessage: messages.add);
    final pending = late.reload();
    late.dispose();
    await pending;
    expect(late.loaded, isFalse);
  });
}
