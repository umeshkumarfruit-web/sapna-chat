import 'dart:async';

import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/blocked_users/data/blocked_user_repository.dart';
import 'package:sapna_chat/features/contacts/data/contact_repository.dart';
import 'package:sapna_chat/features/contacts/data/contact_rows.dart';
import 'package:sapna_chat/features/friend_requests/data/friend_request_repository.dart';
import 'package:sapna_chat/features/user_search/data/user_search_repository.dart';
import 'package:sapna_chat/models/contact_model.dart';
import 'package:sapna_chat/models/user_model.dart';

/// A small server in memory with several people on it, for widget tests. It
/// follows the rules of the database functions, and tells both sides when
/// something changes. `supabase/tests` and `test/backend` check the real ones.
class FakePeople {
  FakePeople(List<UserModel> users) : users = {for (final u in users) u.id: u};

  /// 'u1' has one friend, two incoming requests, one sent and one block.
  factory FakePeople.sample() {
    final people = FakePeople([
      _user('u1', 'Aarav Sharma', 'aarav'),
      _user('p-naina', 'Naina Rao', 'naina_rao', about: 'Tea and trains.'),
      _user('p-rohan', 'Rohan Gupta', 'rohan_g'),
      _user('p-sana', 'Sana Qureshi', 'sana_q'),
      _user('p-leela', 'Leela Menon', 'leela'),
      _user('p-omar', 'Omar Farooq', 'omar_f'),
      _user('p-vikram', 'Vikram Singh', 'vikram_s'),
    ]);
    people
      ..friendships.add(_pair('u1', 'p-naina'))
      ..blocked.add(('u1', 'p-vikram'))
      ..pending['r1'] = ('p-rohan', 'u1')
      ..pending['r2'] = ('p-sana', 'u1')
      ..pending['r3'] = ('u1', 'p-leela')
      ..phones['+915550100077'] = 'p-omar';
    return people;
  }

  static UserModel _user(
    String id,
    String name,
    String username, {
    String about = '',
  }) => UserModel(
    id: id,
    name: name,
    username: username,
    phone: '',
    avatar: '',
    about: about,
  );

  static (String, String) _pair(String a, String b) =>
      a.compareTo(b) < 0 ? (a, b) : (b, a);

  final Map<String, UserModel> users;
  final Set<(String, String)> friendships = {};

  /// (blocker, blocked)
  final Set<(String, String)> blocked = {};

  /// Request id to (sender, receiver).
  final Map<String, (String, String)> pending = {};

  /// Only the numbers whose owners allow phone search.
  final Map<String, String> phones = {};

  /// Presence is visible for these people.
  final Set<String> visiblePresence = {'p-naina'};

  /// Makes the next calls fail.
  AppErrorType? failure;
  AppErrorType? searchFailure;
  Duration latency = const Duration(milliseconds: 100);

  final Map<String, StreamController<void>> channels = {};
  final List<String> searches = [];
  int subscriptions = 0;
  int loads = 0;
  int _nextId = 10;

  void signal(String userId) => channels[userId]?.add(null);

  Future<T> _call<T>(T Function() answer) async {
    await Future<void>.delayed(latency);
    if (failure case final type?) throw AppException(type);
    return answer();
  }

  ContactModel? card(String viewer, String id) {
    final user = users[id];
    if (user == null || id == viewer || blocked.contains((id, viewer))) {
      return null;
    }
    final open = pending.entries
        .where((r) => _pair(r.value.$1, r.value.$2) == _pair(viewer, id))
        .firstOrNull;
    return ContactModel(
      user: user,
      requestId: open?.key,
      canSeePresence: visiblePresence.contains(id),
      since: DateTime(2026),
      status: blocked.contains((viewer, id))
          ? ContactStatus.blocked
          : friendships.contains(_pair(viewer, id))
          ? ContactStatus.friend
          : open == null
          ? ContactStatus.none
          : open.value.$1 == viewer
          ? ContactStatus.requestSent
          : ContactStatus.requestReceived,
    );
  }

  List<ContactModel> cards(String viewer, bool Function(ContactStatus) test) =>
      [
        for (final id in users.keys)
          if (card(viewer, id) case final c? when test(c.status)) c,
      ]..sort(byName);

  ContactRepository contacts(String me) => _Contacts(this, me);
  FriendRequestRepository requests(String me) => _Requests(this, me);
  BlockedUserRepository blocks(String me) => _Blocks(this, me);
  UserSearchRepository search(String me) => _Search(this, me);
}

class _Contacts implements ContactRepository {
  _Contacts(this.server, this.me);
  final FakePeople server;
  final String me;

  @override
  Future<List<ContactModel>> fetchAll() {
    server.loads++;
    return server._call(
      () => server.cards(
        me,
        (s) => s != ContactStatus.none && s != ContactStatus.blocked,
      ),
    );
  }

  @override
  Future<ContactModel?> fetchProfile(String userId) =>
      server._call(() => server.card(me, userId));

  @override
  Future<void> removeFriend(String userId) => server._call(() {
    server.friendships.remove(FakePeople._pair(me, userId));
    server
      ..signal(me)
      ..signal(userId);
  });

  @override
  Stream<void> changes(String userId) {
    server.subscriptions++;
    final controller = StreamController<void>();
    controller
      ..onListen = (() => controller.add(null))
      ..onCancel = () async {
        server.channels.remove(userId);
        server.subscriptions--;
      };
    server.channels[userId] = controller;
    return controller.stream;
  }
}

class _Requests implements FriendRequestRepository {
  _Requests(this.server, this.me);
  final FakePeople server;
  final String me;

  @override
  Future<String> send(String userId) => server._call(() {
    if (server.blocked.contains((userId, me))) {
      throw const AppException(AppErrorType.userUnavailable);
    }
    final error = switch (server.card(me, userId)?.status) {
      null => AppErrorType.userUnavailable,
      ContactStatus.friend => AppErrorType.alreadyFriends,
      ContactStatus.requestSent => AppErrorType.friendRequestPending,
      ContactStatus.requestReceived => AppErrorType.friendRequestReceived,
      ContactStatus.blocked => AppErrorType.userBlocked,
      ContactStatus.none => null,
    };
    if (error != null) throw AppException(error);
    final id = 'r${server._nextId++}';
    server.pending[id] = (me, userId);
    server
      ..signal(me)
      ..signal(userId);
    return id;
  });

  Future<void> _close(String id, {required bool bySender, bool make = false}) =>
      server._call(() {
        final request = server.pending[id];
        if (request == null || (bySender ? request.$1 : request.$2) != me) {
          throw const AppException(AppErrorType.friendRequestGone);
        }
        server.pending.remove(id);
        if (make) {
          server.friendships.add(FakePeople._pair(request.$1, request.$2));
        }
        server
          ..signal(request.$1)
          ..signal(request.$2);
      });

  @override
  Future<void> accept(String requestId) =>
      _close(requestId, bySender: false, make: true);
  @override
  Future<void> reject(String requestId) => _close(requestId, bySender: false);
  @override
  Future<void> cancel(String requestId) => _close(requestId, bySender: true);
}

class _Blocks implements BlockedUserRepository {
  _Blocks(this.server, this.me);
  final FakePeople server;
  final String me;

  @override
  Future<List<ContactModel>> fetchAll() =>
      server._call(() => server.cards(me, (s) => s == ContactStatus.blocked));

  @override
  Future<void> block(String userId) => server._call(() {
    final pair = FakePeople._pair(me, userId);
    final hadLink =
        server.friendships.remove(pair) ||
        server.pending.values.any((r) => FakePeople._pair(r.$1, r.$2) == pair);
    server.pending.removeWhere((_, r) => FakePeople._pair(r.$1, r.$2) == pair);
    server.blocked.add((me, userId));
    server.signal(me);
    if (hadLink) server.signal(userId);
  });

  @override
  Future<void> unblock(String userId) => server._call(() {
    server.blocked.remove((me, userId));
    server.signal(me);
  });
}

class _Search implements UserSearchRepository {
  _Search(this.server, this.me);
  static const int pageSize = 20;
  final FakePeople server;
  final String me;

  @override
  Future<SearchPage> search(
    String query, {
    String? phone,
    SearchCursor? after,
  }) async {
    server.searches.add(query);
    await Future<void>.delayed(server.latency);
    if (server.searchFailure case final type?) throw AppException(type);
    final needle = query.toLowerCase().replaceFirst('@', '');
    final all =
        server
            .cards(me, (s) => s != ContactStatus.blocked)
            .where(
              (c) =>
                  c.user.username.contains(needle) ||
                  c.user.name.toLowerCase().contains(needle) ||
                  server.phones[phone] == c.user.id,
            )
            .where(
              (c) =>
                  after == null ||
                  c.user.username.compareTo(after.username) > 0,
            )
            .toList()
          ..sort((a, b) => a.user.username.compareTo(b.user.username));
    final page = all.take(pageSize).toList();
    return SearchPage(
      people: page,
      next: page.length < pageSize
          ? null
          : SearchCursor(rank: 0, username: page.last.user.username),
    );
  }
}
