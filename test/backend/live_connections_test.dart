import 'package:flutter_test/flutter_test.dart';
import 'package:sapna_chat/core/config/environment_config.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/authentication/data/auth_repository.dart';
import 'package:sapna_chat/features/blocked_users/data/blocked_user_repository.dart';
import 'package:sapna_chat/features/contacts/data/contact_repository.dart';
import 'package:sapna_chat/features/friend_requests/data/friend_request_repository.dart';
import 'package:sapna_chat/features/presence/data/presence_repository.dart';
import 'package:sapna_chat/features/profile/data/profile_repository.dart';
import 'package:sapna_chat/features/settings/data/settings_repository.dart';
import 'package:sapna_chat/features/user_search/data/user_search_repository.dart';
import 'package:sapna_chat/models/contact_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/live_http.dart';

/// Contacts, requests, search and blocks through the app's real repositories,
/// as two people. Needs the same values as `live_backend_test.dart`, and never
/// production. Run the two files one after the other: they share the accounts.
///
/// Instead of codes it also takes two access tokens, for a database and Data
/// API without Supabase Auth and Realtime. The Realtime test is skipped then.
const String _phoneA = String.fromEnvironment('TEST_PHONE_A');
const String _phoneB = String.fromEnvironment('TEST_PHONE_B');
const String _otp = String.fromEnvironment('TEST_OTP');
const String _tokenA = String.fromEnvironment('TEST_TOKEN_A');
const String _tokenB = String.fromEnvironment('TEST_TOKEN_B');
const String _idA = String.fromEnvironment('TEST_ID_A');
const String _idB = String.fromEnvironment('TEST_ID_B');
const bool _hasTokens = _tokenA != '' && _tokenB != '';

class _Person {
  _Person(this.client, this.id)
    : profiles = SupabaseProfileRepository(client),
      settings = SupabaseSettingsRepository(client),
      presence = SupabasePresenceRepository(client),
      contacts = SupabaseContactRepository(client),
      requests = SupabaseFriendRequestRepository(client),
      blocks = SupabaseBlockedUserRepository(client),
      search = SupabaseUserSearchRepository(client);

  final SupabaseClient client;
  final String id;
  final ProfileRepository profiles;
  final SettingsRepository settings;
  final PresenceRepository presence;
  final ContactRepository contacts;
  final FriendRequestRepository requests;
  final BlockedUserRepository blocks;
  final UserSearchRepository search;

  static Future<_Person> open(String phone, String token, String id) async {
    if (_hasTokens) {
      return _Person(
        SupabaseClient(
          EnvironmentConfig.supabaseUrl,
          EnvironmentConfig.supabasePublishableKey,
          accessToken: () async => token,
        ),
        id,
      );
    }
    final client = SupabaseClient(
      EnvironmentConfig.supabaseUrl,
      EnvironmentConfig.supabasePublishableKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        autoRefreshToken: false,
      ),
    );
    final auth = SupabaseAuthRepository(client);
    // The server allows one code per number every few seconds.
    for (var attempt = 0; ; attempt++) {
      try {
        await auth.requestCode(phone, createAccount: true);
        break;
      } on AppException catch (error) {
        if (error.type != AppErrorType.rateLimited || attempt == 15) rethrow;
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }
    return _Person(client, (await auth.verifyCode(phone, _otp)).id);
  }

  Future<ContactModel?> see(_Person other) => contacts.fetchProfile(other.id);
  Future<ContactStatus?> statusOf(_Person other) async =>
      (await see(other))?.status;
}

Matcher _fails(AppErrorType type) => throwsA(AppException(type));

void main() {
  final canRun =
      EnvironmentConfig.supabaseUrl.isNotEmpty &&
      _phoneA.isNotEmpty &&
      _phoneB.isNotEmpty &&
      (_otp.isNotEmpty || _hasTokens);

  group(
    'Live connections',
    skip: canRun ? false : 'No test backend configured',
    () {
      late _Person a;
      late _Person b;
      final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
      final nameA = 'lina_$stamp';
      final nameB = 'luka_$stamp';

      setUpAll(() async {
        allowRealHttp();
        a = await _Person.open(_phoneA, _tokenA, _idA);
        b = await _Person.open(_phoneB, _tokenB, _idB);
        await a.profiles.complete(
          name: 'Lina Test$stamp',
          username: nameA,
          bio: 'Hi',
          avatarPath: null,
        );
        await b.profiles.complete(
          name: 'Luka Test$stamp',
          username: nameB,
          bio: '',
          avatarPath: null,
        );
      });

      /// Strangers with default privacy, whatever an earlier run left behind.
      setUp(() async {
        for (final (me, other) in [(a, b), (b, a)]) {
          await me.blocks.unblock(other.id);
          await me.contacts.removeFriend(other.id);
          await me.settings.update(me.id, {
            'phone_discoverable': false,
            'last_seen_visibility': 'contacts',
          });
        }
        final open = await a.see(b);
        if (open?.status == ContactStatus.requestSent) {
          await a.requests.cancel(open!.requestId!);
        } else if (open?.status == ContactStatus.requestReceived) {
          await a.requests.reject(open!.requestId!);
        }
      });

      tearDownAll(() async {
        await a.client.dispose();
        await b.client.dispose();
      });

      test('search by username and name, in pages, without myself', () async {
        Future<List<String>> names(String query) async => [
          for (final c in (await b.search.search(query)).people)
            c.user.username,
        ];
        expect(await names(nameA.toUpperCase()), [nameA]);
        expect(await names('@${nameA.substring(0, nameA.length - 1)}'), [
          nameA,
        ]);
        expect(await names('lina test$stamp'), [nameA]);
        expect(await names(nameB), isEmpty);

        final small = SupabaseUserSearchRepository(a.client, pageSize: 1);
        final seen = <String>[];
        SearchCursor? cursor;
        do {
          final page = await small.search('test$stamp', after: cursor);
          seen.addAll(page.people.map((c) => c.user.id));
          cursor = page.next;
        } while (cursor != null);
        expect(seen, [b.id], reason: 'the last page ends the search');
      });

      test('a number finds only someone who allows it', () async {
        Future<List<ContactModel>> find() async =>
            (await b.search.search(_phoneA, phone: _phoneA)).people;
        expect(await find(), isEmpty);
        await a.settings.update(a.id, {'phone_discoverable': true});
        expect((await find()).single.user.id, a.id);
        final raw = await b.client.rpc<List<dynamic>>(
          'search_users',
          params: {'p_query': '', 'p_phone': _phoneA},
        );
        expect('$raw', isNot(contains(_phoneA.substring(1))));
      });

      test('send, refuse repeats, accept, remove', () async {
        final id = await a.requests.send(b.id);
        expect(await a.statusOf(b), ContactStatus.requestSent);
        expect(await b.statusOf(a), ContactStatus.requestReceived);
        await expectLater(
          a.requests.send(b.id),
          _fails(AppErrorType.friendRequestPending),
        );
        await expectLater(
          b.requests.send(a.id),
          _fails(AppErrorType.friendRequestReceived),
        );
        await expectLater(
          a.requests.accept(id),
          _fails(AppErrorType.friendRequestGone),
        );

        await b.requests.accept(id);
        for (final (me, other) in [(a, b), (b, a)]) {
          final mine = await me.contacts.fetchAll();
          final friend = mine.singleWhere((c) => c.user.id == other.id);
          expect(friend.status, ContactStatus.friend);
          expect(friend.canSeePresence, isTrue);
        }
        await b.presence.touch(online: true);
        expect(await a.presence.lastSeen([b.id]), contains(b.id));
        await expectLater(
          a.requests.send(b.id),
          _fails(AppErrorType.alreadyFriends),
        );

        await a.contacts.removeFriend(b.id);
        expect(await b.statusOf(a), ContactStatus.none);
        expect(await a.presence.lastSeen([b.id]), isEmpty);
      });

      test('reject and cancel leave no friendship', () async {
        await b.requests.reject(await a.requests.send(b.id));
        expect(await a.statusOf(b), ContactStatus.none);
        final id = await a.requests.send(b.id);
        await expectLater(
          b.requests.cancel(id),
          _fails(AppErrorType.friendRequestGone),
        );
        await a.requests.cancel(id);
        expect(await b.statusOf(a), ContactStatus.none);
      });

      test(
        'simultaneous actions leave one request and one friendship',
        () async {
          Future<List<String>> attempt(
            List<Future<Object?> Function()> calls,
          ) => Future.wait([
            for (final call in calls)
              call().then((_) => 'ok', onError: (Object e) => '$e'),
          ]);
          final sent = await attempt([
            for (var i = 0; i < 4; i++) ...[
              () => a.requests.send(b.id),
              () => b.requests.send(a.id),
            ],
          ]);
          expect(sent.where((r) => r == 'ok'), hasLength(1), reason: '$sent');

          final open = (await a.see(b))!;
          final (sender, receiver) = open.status == ContactStatus.requestSent
              ? (a, b)
              : (b, a);
          final id = open.requestId!;
          final answers = await attempt([
            () => receiver.requests.accept(id),
            () => sender.requests.cancel(id),
            () => receiver.requests.accept(id),
            () => receiver.requests.reject(id),
          ]);
          expect(
            answers.where((r) => r == 'ok'),
            hasLength(1),
            reason: '$answers',
          );
          final wasAccepted = answers[0] == 'ok' || answers[2] == 'ok';
          expect(
            await a.statusOf(b),
            wasAccepted ? ContactStatus.friend : ContactStatus.none,
          );
        },
      );

      test('a block ends everything and is not revealed', () async {
        await b.requests.accept(await a.requests.send(b.id));
        await a.blocks.block(b.id);
        expect(await a.statusOf(b), ContactStatus.blocked);
        expect((await a.blocks.fetchAll()).map((c) => c.user.id), [b.id]);
        expect(await a.contacts.fetchAll(), isEmpty);
        expect((await a.search.search(nameB)).people, isEmpty);

        expect(await b.see(a), isNull);
        expect(await b.blocks.fetchAll(), isEmpty);
        expect((await b.search.search(nameA)).people, isEmpty);
        await expectLater(
          b.requests.send(a.id),
          _fails(AppErrorType.userUnavailable),
        );
        await b.blocks.unblock(a.id);
        expect(await b.see(a), isNull, reason: 'only A can lift it');

        await a.blocks.unblock(b.id);
        expect(await b.statusOf(a), ContactStatus.none);
      });

      test('tables cannot be written directly', () async {
        final id = await a.requests.send(b.id);
        final attempts = <String, Future<Object?> Function()>{
          'forge a request': () => b.client.from('friend_requests').insert({
            'sender_id': a.id,
            'receiver_id': b.id,
          }),
          'accept in the table': () => a.client
              .from('friend_requests')
              .update({'status': 'accepted'})
              .eq('id', id),
          'forge a friendship': () => a.client.from('friendships').insert({
            'user_one_id': a.id,
            'user_two_id': b.id,
          }),
          'forge a block': () => b.client.from('blocked_users').insert({
            'blocker_id': a.id,
            'blocked_user_id': b.id,
          }),
        };
        for (final MapEntry(key: what, value: run) in attempts.entries) {
          await expectLater(
            run(),
            throwsA(
              isA<PostgrestException>().having((e) => e.code, 'code', '42501'),
            ),
            reason: what,
          );
        }
        final visitor = SupabaseClient(
          EnvironmentConfig.supabaseUrl,
          EnvironmentConfig.supabasePublishableKey,
        );
        for (final table in [
          'friend_requests',
          'friendships',
          'blocked_users',
        ]) {
          await expectLater(
            visitor.from(table).select(),
            throwsA(isA<PostgrestException>()),
            reason: table,
          );
        }
        await visitor.dispose();
      });

      test('an address that is no id is simply nobody', () async {
        expect(await a.contacts.fetchProfile('kabir'), isNull);
      });

      test('the other side hears about every change', () async {
        if (_hasTokens) return markTestSkipped('Needs Supabase Realtime');
        var signals = 0;
        final channel = b.contacts.changes(b.id).listen((_) => signals++);
        Future<void> hears(String what, Future<void> Function() act) async {
          final before = signals;
          await act();
          for (var i = 0; i < 100 && signals == before; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          expect(signals, greaterThan(before), reason: what);
        }

        await hears('connecting', () async {});
        late String id;
        await hears('request', () async => id = await a.requests.send(b.id));
        await hears('cancel', () => a.requests.cancel(id));
        id = await a.requests.send(b.id);
        await hears('accept', () => b.requests.accept(id));
        await hears('remove', () => a.contacts.removeFriend(b.id));
        await channel.cancel();
      });
    },
  );
}
