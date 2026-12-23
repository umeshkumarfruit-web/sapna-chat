import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/contacts/controllers/contacts_controller.dart';
import 'package:sapna_chat/features/friend_requests/providers/friend_requests_provider.dart';
import 'package:sapna_chat/features/user_search/data/phone_query.dart';
import 'package:sapna_chat/models/contact_model.dart';
import 'package:sapna_chat/models/user_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'helpers/fake_people.dart';
import 'helpers/test_app.dart';

ContactStatus? _status(TestApp app, String id) =>
    app.container.read(connectionsByIdProvider)?[id]?.status;

Future<void> _search(TestApp app, String text) async {
  await app.tester.enterText(find.byType(TextField), text);
  await app.settle(900);
}

void main() {
  group('Contacts', () {
    appTest('three lists show friends and both kinds of requests', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      expect(find.text('Naina Rao'), findsOneWidget);
      expect(find.text('Vikram Singh'), findsNothing, reason: 'blocked');
      await _search(app, 'nobody');
      expect(find.text('No contact found'), findsOneWidget);
      await _search(app, '@NAINA');
      expect(find.text('Naina Rao'), findsOneWidget);

      await tester.tap(find.text('Incoming (2)'));
      await app.settle(600);
      expect(find.text('Rohan Gupta'), findsOneWidget);
      expect(find.text('@sana_q'), findsOneWidget);
      await tester.tap(find.text('Sent (1)'));
      await app.settle(600);
      expect(find.text('Leela Menon'), findsOneWidget);
      expect(find.textContaining('Pending'), findsOneWidget);
      await app.close();
    });

    appTest('accept, reject and cancel update the lists at once', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      expect(app.container.read(pendingRequestsProvider), 2);
      await tester.tap(find.text('Incoming (2)'));
      await app.settle(600);
      await tester.tap(find.byTooltip('Reject Sana'));
      await app.settle(600);
      expect(find.text('Request rejected.'), findsOneWidget);
      expect(_status(app, 'p-sana'), isNull);
      await tester.tap(find.text('Accept'));
      await app.settle(600);
      expect(find.text('You and Rohan are now friends.'), findsOneWidget);
      expect(_status(app, 'p-rohan'), ContactStatus.friend);
      expect(find.text('No pending requests'), findsOneWidget);
      expect(app.backend.people.friendships, hasLength(2));

      await tester.tap(find.text('Sent (1)'));
      await app.settle(600);
      await tester.tap(find.text('Cancel'));
      await app.settle(600);
      expect(find.text('No sent requests'), findsOneWidget);
      expect(app.backend.people.pending, isEmpty);
      await app.close();
    });

    appTest('two quick taps send one action', (tester) async {
      final app = await startApp(tester, at: AppRoutes.user('p-omar'));
      await tester.tap(find.text('Add friend'));
      await tester.tap(find.text('Add friend'));
      await app.settle(800);
      expect(find.text('Request sent'), findsOneWidget);
      expect(find.text('Friend request sent to Omar.'), findsOneWidget);
      expect(
        app.backend.people.pending.values.where((r) => r.$2 == 'p-omar'),
        hasLength(1),
      );
      await app.close();
    });

    appTest('a refused action says why and corrects the screen', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      await tester.tap(find.text('Incoming (2)'));
      await app.settle(600);
      // Rohan cancelled, and the signal got lost.
      app.backend.people.pending.remove('r1');
      app.backend.people.pending.remove('r2');
      await tester.tap(find.text('Accept').first);
      await app.settle(600);
      expect(find.text(AppErrorType.friendRequestGone.message), findsOneWidget);
      expect(find.text('No pending requests'), findsOneWidget);
      await app.close();
    });

    appTest('a list that will not load offers another try', (tester) async {
      final people = FakePeople.sample()..failure = AppErrorType.network;
      final app = await startApp(
        tester,
        at: AppRoutes.contacts,
        backend: TestBackend(people: people),
      );
      expect(find.text('Your contacts could not be loaded.'), findsOneWidget);
      people.failure = null;
      await tester.tap(find.text('Try again'));
      await app.settle(800);
      expect(find.text('Naina Rao'), findsOneWidget);
      await app.close();
    });

    appTest('removing a friend asks first', (tester) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      Future<void> remove(String answer) async {
        await tester.tap(find.byTooltip('Options for Naina'));
        await app.settle(400);
        await tester.tap(find.text('Remove friend'));
        await app.settle(400);
        await tester.tap(find.text(answer));
        await app.settle(600);
      }

      await remove('Cancel');
      expect(_status(app, 'p-naina'), ContactStatus.friend);
      await remove('Remove');
      expect(_status(app, 'p-naina'), isNull);
      expect(find.text('No contacts yet'), findsOneWidget);
      await app.close();
    });
  });

  group('Realtime', () {
    appTest('the other person acts, and this screen follows', (tester) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      final people = app.backend.people;
      final omar = people.requests('p-omar');

      final id = omar.send('u1');
      await app.settle(900);
      expect(find.text('Incoming (3)'), findsOneWidget);
      omar.cancel(await id).ignore();
      await app.settle(900);
      expect(find.text('Incoming (2)'), findsOneWidget);

      people.requests('p-leela').accept('r3').ignore();
      await app.settle(900);
      expect(find.text('Leela Menon'), findsOneWidget);
      expect(find.text('Sent'), findsOneWidget);

      people.blocks('p-naina').block('u1').ignore();
      await app.settle(900);
      expect(find.text('Naina Rao'), findsNothing);
      await app.close();
    });

    appTest('an open profile follows the connection', (tester) async {
      final app = await startApp(tester, at: AppRoutes.user('p-leela'));
      expect(find.text('Request sent'), findsOneWidget);
      app.backend.people.requests('p-leela').accept('r3').ignore();
      await app.settle(900);
      expect(find.text('Friends'), findsOneWidget);
      app.backend.people.blocks('p-leela').block('u1').ignore();
      await app.settle(900);
      expect(find.text('Person not found'), findsOneWidget);
      await app.close();
    });

    appTest('there is one subscription, and it ends with the session', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      final people = app.backend.people;
      await app.go(AppRoutes.settingsBlocked);
      await app.go(AppRoutes.user('p-naina'));
      await app.go(AppRoutes.findPeople);
      expect(people.subscriptions, 1);
      app.backend.auth.emit(null);
      await app.settle(500);
      expect(people.subscriptions, 0);
      expect(app.container.read(contactsProvider).value, isEmpty);
      await app.close();
    });

    appTest('many signals together cause one reload, also after a gap', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      final people = app.backend.people;
      final before = people.loads;
      // What happened while offline arrives with the signal after reconnecting.
      people.pending['r9'] = ('p-omar', 'u1');
      for (var i = 0; i < 5; i++) {
        people.signal('u1');
      }
      await app.settle(900);
      expect(people.loads, before + 1);
      expect(find.text('Incoming (3)'), findsOneWidget);
      await app.close();
    });
  });

  group('Presence', () {
    appTest('only people who share it are followed', (tester) async {
      final app = await startApp(tester, at: AppRoutes.contacts);
      final watched = app.backend.presence.watched;
      expect(watched.keys, ['p-naina']);
      expect(find.text('Offline'), findsOneWidget);
      watched['p-naina']!.add(true);
      await app.settle(300);
      expect(find.text('Online'), findsOneWidget);
      await tester.tap(find.text('Incoming (2)'));
      await app.settle(900);
      expect(watched.keys, ['p-naina'], reason: 'the others keep it private');
      await app.close();
    });

    appTest('a profile shows last seen when allowed', (tester) async {
      final app = await startApp(tester, at: AppRoutes.user('p-naina'));
      expect(find.textContaining('Last seen'), findsOneWidget);
      await app.go(AppRoutes.user('p-omar'));
      expect(find.textContaining('Last seen'), findsNothing);
      expect(find.text('Offline'), findsNothing);
      await app.close();
    });
  });

  group('Search', () {
    appTest('waits for typing to stop, then finds people', (tester) async {
      final app = await startApp(tester, at: AppRoutes.findPeople);
      final searches = app.backend.people.searches;
      for (final text in ['o', 'om', 'oma', 'omar']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(searches, isEmpty);
      await app.settle(900);
      expect(searches, ['omar']);
      expect(find.text('Omar Farooq'), findsOneWidget);
      await tester.tap(find.byTooltip('Add Omar as a friend'));
      await app.settle(600);
      expect(_status(app, 'p-omar'), ContactStatus.requestSent);
      expect(find.text('Cancel'), findsOneWidget);
      // Omar answers while the results are open.
      app.backend.people
          .requests('p-omar')
          .accept(app.backend.people.pending.keys.last)
          .ignore();
      await app.settle(900);
      expect(find.byTooltip('Options for Omar'), findsOneWidget);
      await app.close();
    });

    appTest('names, empty results, blocked people and yourself', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.findPeople);
      await _search(app, 'qureshi');
      expect(find.text('Sana Qureshi'), findsOneWidget);
      for (final hidden in ['vikram', 'aarav', 'zzz']) {
        await _search(app, hidden);
        expect(find.text('Nobody found'), findsOneWidget, reason: hidden);
      }
      await _search(app, 'v');
      expect(find.text('Who are you looking for?'), findsOneWidget);
      await app.close();
    });

    appTest('numbers find only people who allow it', (tester) async {
      final app = await startApp(tester, at: AppRoutes.findPeople);
      await _search(app, '55501 00077');
      expect(find.text('Omar Farooq'), findsOneWidget);
      expect(find.textContaining('00077'), findsOneWidget, reason: 'typed');
      await _search(app, '55501 00078');
      expect(find.textContaining('may not allow'), findsOneWidget);
      await app.close();
    });

    appTest('errors can be retried', (tester) async {
      final app = await startApp(tester, at: AppRoutes.findPeople);
      app.backend.people.searchFailure = AppErrorType.network;
      await _search(app, 'omar');
      expect(find.text(AppErrorType.network.message), findsOneWidget);
      app.backend.people.searchFailure = null;
      await tester.tap(find.text('Try again'));
      await app.settle(600);
      expect(find.text('Omar Farooq'), findsOneWidget);
      await app.close();
    });

    appTest('more people load while scrolling', (tester) async {
      final people = FakePeople([
        for (var i = 100; i < 145; i++)
          UserModel(
            id: 'n$i',
            name: 'Person $i',
            username: 'person_$i',
            phone: '',
            avatar: '',
          ),
      ]);
      final app = await startApp(
        tester,
        at: AppRoutes.findPeople,
        backend: TestBackend(people: people),
      );
      await _search(app, 'person');
      expect(people.searches, hasLength(1));
      await tester.scrollUntilVisible(
        find.text('Person 144'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 60,
      );
      await app.settle(300);
      expect(find.text('Person 144'), findsOneWidget);
      expect(people.searches, hasLength(3));
      await app.close();
    });

    appTest('a failed page keeps the list and is not repeated by itself', (
      tester,
    ) async {
      final people = FakePeople([
        for (var i = 100; i < 125; i++)
          UserModel(
            id: 'n$i',
            name: 'Person $i',
            username: 'person_$i',
            phone: '',
            avatar: '',
          ),
      ]);
      final app = await startApp(
        tester,
        at: AppRoutes.findPeople,
        backend: TestBackend(people: people),
      );
      await _search(app, 'person');
      people.searchFailure = AppErrorType.network;
      for (var i = 0; i < 3; i++) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -1500),
        );
        await app.settle(500);
      }
      expect(people.searches, hasLength(2));
      people.searchFailure = null;
      await tester.tap(find.text('Load more'));
      await app.settle(600);
      expect(people.searches, hasLength(3));
      expect(find.text('Load more'), findsNothing);
      await app.close();
    });
  });

  group('Blocking', () {
    appTest('block from a profile, then unblock in settings', (tester) async {
      final app = await startApp(tester, at: AppRoutes.user('p-naina'));
      await tester.scrollUntilVisible(find.text('Block Naina'), 200);
      await tester.tap(find.text('Block Naina'));
      await app.settle(400);
      await tester.tap(find.text('Block'));
      await app.settle(900);
      expect(find.text('You blocked this person'), findsOneWidget);
      expect(find.text('Block Naina'), findsNothing);
      expect(app.backend.people.friendships, isEmpty);

      await app.go(AppRoutes.settingsPrivacy);
      expect(find.text('2 blocked'), findsOneWidget);
      await app.go(AppRoutes.settingsBlocked);
      expect(find.text('Naina Rao'), findsOneWidget);
      await tester.tap(find.text('Unblock').first);
      await app.settle(600);
      expect(find.text('Naina Rao'), findsNothing);
      await tester.tap(find.text('Unblock'));
      await app.settle(600);
      expect(find.text('Nobody is blocked'), findsOneWidget);
      await app.close();
    });

    appTest('someone who blocked me cannot be reached', (tester) async {
      final app = await startApp(tester, at: AppRoutes.user('p-omar'));
      app.backend.people.blocked.add(('p-omar', 'u1'));
      await tester.tap(find.text('Add friend'));
      await app.settle(600);
      expect(find.text(AppErrorType.userUnavailable.message), findsOneWidget);
      await app.close();
    });
  });

  appTest('my own profile link opens my profile', (tester) async {
    final app = await startApp(tester, at: AppRoutes.user('u1'));
    expect(find.text('My profile'), findsOneWidget);
    await app.close();
  });

  appTest('phone discovery is off until it is turned on', (tester) async {
    final app = await startApp(tester, at: AppRoutes.settingsPrivacy);
    expect(app.backend.settings.settings.phoneDiscoverable, isFalse);
    await tester.scrollUntilVisible(find.text('Find me by mobile number'), 200);
    await tester.tap(find.text('Find me by mobile number'));
    await app.settle(300);
    expect(app.backend.settings.writes, [
      {'phone_discoverable': true},
    ]);
    await app.close();
  });

  group('phoneFromQuery', () {
    String? read(String query, [String own = '+915550100001']) =>
        phoneFromQuery(query, ownPhone: own);

    test('reads whole numbers in every usual form', () {
      for (final text in [
        '+91 98765 43210',
        '0091 9876543210',
        '98765-43210',
        '09876543210',
        '919876543210',
      ]) {
        expect(read(text), '+919876543210', reason: text);
      }
      expect(read('(212) 555-0100', '+12125550199'), '+12125550100');
    });

    test('leaves usernames and parts of numbers alone', () {
      for (final text in [
        'asha',
        'asha_9876543210',
        '98765',
        '',
        '+',
        '1' * 16,
      ]) {
        expect(read(text), isNull, reason: text);
      }
      expect(read('9876543210', ''), isNull);
    });
  });

  test('refusals from the server get their own message', () {
    const answers = {
      'request_pending': AppErrorType.friendRequestPending,
      'request_received': AppErrorType.friendRequestReceived,
      'request_unavailable': AppErrorType.friendRequestGone,
      'request_limit': AppErrorType.friendRequestLimit,
      'already_friends': AppErrorType.alreadyFriends,
      'user_unavailable': AppErrorType.userUnavailable,
      'user_blocked': AppErrorType.userBlocked,
    };
    for (final MapEntry(key: message, value: type) in answers.entries) {
      expect(
        AppException.from(PostgrestException(message: message, code: 'P0001'))
            .type,
        type,
      );
    }
  });
}
