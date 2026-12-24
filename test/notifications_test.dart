import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/authentication/providers/sign_out_provider.dart';
import 'package:sapna_chat/features/notifications/call_notifications.dart';
import 'package:sapna_chat/features/notifications/message_notifications.dart';

import 'helpers/test_app.dart';

PushMessage _from(String chatId) => PushMessage.parse({
  'conversation_id': chatId,
  'title': 'Naina',
  'body': 'Bring tea',
  'sent_at': '1700000000000',
  'reply_key': 'key',
})!;

void main() {
  appTest('signing in registers the device, signing out removes it', (
    tester,
  ) async {
    final backend = TestBackend();
    final app = await startApp(tester, at: AppRoutes.chats, backend: backend);
    expect(backend.pushTokens.log, ['+device-1']);
    backend.push.tokensOut.add('device-2');
    await app.settle(200);
    expect(backend.pushTokens.log.last, '+device-2');

    unawaited(app.container.read(signOutProvider)());
    await app.settle();
    expect(backend.pushTokens.log.last, '-device-2');
    expect(backend.push.log, contains('disabled'));
    await app.close();
  });

  appTest('nobody is asked before signing in', (tester) async {
    final backend = TestBackend(signedIn: false);
    final app = await startApp(tester, at: AppRoutes.login, backend: backend);
    expect(backend.push.log, isEmpty);
    await app.close();
  });

  appTest('a failure does not stop anyone from signing out', (tester) async {
    final backend = TestBackend()..pushTokens.isBroken = true;
    final app = await startApp(tester, at: AppRoutes.chats, backend: backend);
    unawaited(app.container.read(signOutProvider)());
    await app.settle();
    expect(app.location, AppRoutes.login);
    await app.close();
  });

  appTest('a tap opens the conversation and clears its notification', (
    tester,
  ) async {
    final backend = TestBackend();
    final app = await startApp(
      tester,
      at: AppRoutes.settings,
      backend: backend,
    );
    backend.push.openedOut.add('c-naina');
    await app.settle();
    expect(app.location, AppRoutes.chat('c-naina'));
    expect(backend.push.log, contains('clear c-naina'));
    await app.close();
  });

  appTest('a tap that starts the app opens the conversation', (tester) async {
    final backend = TestBackend()..push.launchChat = 'c-naina';
    final app = await startApp(tester, at: AppRoutes.splash, backend: backend);
    await app.settle(1500);
    expect(app.location, AppRoutes.chat('c-naina'));
    await app.close();
  });

  appTest('the open conversation stays quiet, others do not', (tester) async {
    final backend = TestBackend();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final app = await startApp(
      tester,
      at: AppRoutes.chat('c-naina'),
      backend: backend,
    );
    backend.push.receivedOut
      ..add(_from('c-naina'))
      ..add(_from('c-other'));
    await app.settle(200);
    expect(backend.push.log.where((l) => l.startsWith('show')), [
      'show c-other',
    ]);
    await app.close();
  });

  test('a message survives the trip through the notification', () {
    final message = PushMessage.fromPayload(_from('c1').payload)!;
    expect(
      (message.chatId, message.sender, message.text, message.replyKey),
      ('c1', 'Naina', 'Bring tea', 'key'),
    );
    expect(message.sentAt.millisecondsSinceEpoch, 1700000000000);
    expect(PushMessage.parse(const {'other': 'x'}), isNull);
    expect(PushMessage.fromPayload('not json'), isNull);
  });

  test('a call survives the trip through the notification', () {
    final call = CallPush.fromPayload(
      CallPush.parse(const {
        'call_id': 'k',
        'title': 'Naina',
        'call_type': 'video',
        'sent_at': '1700000000000',
        'call_key': 'key',
      })!.payload,
    )!;
    expect(
      (call.callId, call.caller, call.isVideo, call.isOver, call.key),
      ('k', 'Naina', true, false, 'key'),
    );
    expect(call.sentAt.millisecondsSinceEpoch, 1700000000000);
    expect(
      CallPush.parse(const {'call_id': 'k', 'ended': 'true'})!.isOver,
      isTrue,
    );
    expect(CallPush.fromPayload(_from('c1').payload), isNull);
    expect(PushMessage.fromPayload(call.payload), isNull);
  });

  test('Decline tells the server without a session', () async {
    late http.Request sent;
    final isTold = await NotificationReply.decline(
      'key',
      url: 'https://abc.supabase.co',
      key: 'sb_publishable_x',
      client: MockClient((request) async {
        sent = request;
        return http.Response('', 204);
      }),
    );
    expect(isTold, isTrue);
    expect(sent.url.path, '/rest/v1/rpc/decline_from_notification');
    expect(jsonDecode(sent.body), {'call_key': 'key'});
  });

  test('a closed app tells the server that a message arrived', () async {
    final requests = <http.Request>[];
    final isTold = await NotificationReply.delivered(
      'key',
      url: 'https://abc.supabase.co',
      key: 'sb_publishable_x',
      pause: Duration.zero,
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('', requests.length == 1 ? 503 : 204);
      }),
    );
    expect(isTold, isTrue);
    expect(requests.last.url.path, '/rest/v1/rpc/delivered_from_notification');
    expect(jsonDecode(requests.last.body), {'reply_key': 'key'});
  });

  group('A reply', () {
    Future<(bool, List<http.Request>)> reply(List<int> answers) async {
      final requests = <http.Request>[];
      final isSent = await NotificationReply.send(
        'key',
        'On my way',
        url: 'https://abc.supabase.co',
        key: 'sb_publishable_x',
        pause: Duration.zero,
        client: MockClient((request) async {
          requests.add(request);
          final status = answers[requests.length - 1];
          if (status == 0) throw http.ClientException('offline');
          return http.Response('', status);
        }),
      );
      return (isSent, requests);
    }

    test('goes to the server with its key', () async {
      final (isSent, requests) = await reply([204]);
      expect(isSent, isTrue);
      expect(requests.single.url.path, '/rest/v1/rpc/reply_from_notification');
      expect(
        jsonDecode(requests.single.body),
        containsPair('content', 'On my way'),
      );
    });

    test('is tried again as the same message', () async {
      final (isSent, requests) = await reply([0, 503, 204]);
      expect(isSent, isTrue);
      expect({for (final r in requests) r.body}, hasLength(1));
    });

    test('gives up when refused or offline', () async {
      expect((await reply([400])).$1, isFalse);
      expect((await reply([0, 0, 0])).$1, isFalse);
    });
  });
}
