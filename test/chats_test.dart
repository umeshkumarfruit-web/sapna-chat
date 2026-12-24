import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/chats/controllers/chats_controller.dart';
import 'package:sapna_chat/features/media_sharing/data/media_rules.dart';
import 'package:sapna_chat/features/messages/controllers/conversation_controller.dart';
import 'package:sapna_chat/models/message_model.dart';

import 'helpers/test_app.dart';

final String _naina = AppRoutes.chat('c-naina');

extension on TestApp {
  Future<void> write(String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await settle(500);
  }

  Future<void> act(String message, String action) async {
    await tester.longPress(find.text(message).last);
    await settle(500);
    await tester.tap(find.text(action).last);
    await settle(500);
  }

  List<MessageModel> get messages =>
      container.read(messagesProvider('c-naina'));
}

void main() {
  appTest('the list shows real chats, and the archive apart', (tester) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    expect(find.text('Bring tea'), findsOneWidget);
    expect(app.container.read(chatProvider('c-naina'))!.unreadCount, 2);
    expect(find.text('Leela Menon'), findsNothing);
    expect(find.text('Archived'), findsOneWidget);
    expect(app.backend.chats.deliveries, 1);
    await tester.tap(find.text('Unread'));
    await app.settle(300);
    expect(find.text('Omar Farooq'), findsNothing);
    await app.close();
  });

  appTest('pin, mute, archive and a failed change', (tester) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    Future<void> act(String chat, String action) async {
      await tester.longPress(find.text(chat));
      await app.settle(500);
      await tester.tap(find.text(action));
      await app.settle(500);
    }

    await act('Omar Farooq', 'Pin to top');
    expect(find.text('Pinned'), findsOneWidget);
    expect(app.container.read(chatRowsProvider(false)).first.id, 'c-omar');
    await act('Omar Farooq', 'Mute');
    expect(app.container.read(chatProvider('c-omar'))!.isMuted, isTrue);
    app.backend.chats.failure = AppErrorType.network;
    await act('Omar Farooq', 'Unpin');
    expect(app.container.read(chatProvider('c-omar'))!.isPinned, isTrue);
    expect(find.text(AppErrorType.network.message), findsOneWidget);
    app.backend.chats.failure = null;
    await act('Omar Farooq', 'Archive');
    expect(app.container.read(chatRowsProvider(true)), hasLength(2));
    expect(app.container.read(chatProvider('c-omar'))!.isPinned, isFalse);
    await app.close();
  });

  appTest('opening a chat reads it and marks where it began', (tester) async {
    final app = await startApp(tester, at: _naina);
    expect(find.text('Unread messages'), findsOneWidget);
    expect(app.backend.chats.readBy('u1', 'c-naina'), 3);
    expect(app.container.read(unreadChatsProvider), 0);
    // A new message is read too, once, while the chat is open.
    final reads = app.backend.chats.reads;
    app.backend.chats.write('c-naina', 'p-naina', 'And biscuits');
    await app.settle(600);
    expect(find.text('And biscuits'), findsOneWidget);
    expect(app.backend.chats.readBy('u1', 'c-naina'), 4);
    expect(app.backend.chats.reads, reads + 1);
    // Behind another page it stays unread.
    app.router.push(AppRoutes.settings).ignore();
    await app.settle();
    app.backend.chats.write('c-naina', 'p-naina', 'Where are you?');
    await app.settle(600);
    expect(app.backend.chats.readBy('u1', 'c-naina'), 4);
    app.router.pop();
    await app.settle();
    expect(app.backend.chats.readBy('u1', 'c-naina'), 5);
    await app.close();
  });

  appTest('send, then sent, delivered and read', (tester) async {
    final app = await startApp(tester, at: _naina);
    await tester.enterText(find.byType(TextField), 'On my way');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    MessageStatus status() => app.container
        .read(chatProvider('c-naina'))!
        .statusOf(app.messages.last);
    expect(status(), MessageStatus.sending);
    await app.settle(500);
    expect(find.text('On my way'), findsOneWidget);
    expect(status(), MessageStatus.sent);
    app.backend.chats.markReadBy('p-naina', 'c-naina');
    await app.settle(500);
    expect(status(), MessageStatus.read);
    await app.close();
  });

  appTest('info shows when a message arrived and was seen', (tester) async {
    final app = await startApp(tester, at: _naina);
    await app.write('On my way');
    await app.act('On my way', 'Info');
    expect(find.text('Not delivered yet'), findsOneWidget);
    expect(find.text('Not seen yet'), findsOneWidget);
    // Both appear while the sheet is open.
    app.backend.chats.markDeliveredTo(
      'p-naina',
      'c-naina',
      at: DateTime(2020, 3, 4, 9, 5),
    );
    await app.settle(500);
    expect(find.text('4 Mar 2020, 9:05 AM'), findsOneWidget);
    expect(find.text('Not seen yet'), findsOneWidget);
    app.backend.chats.markReadBy(
      'p-naina',
      'c-naina',
      at: DateTime(2020, 3, 4, 18, 30),
    );
    await app.settle(500);
    expect(find.text('4 Mar 2020, 6:30 PM'), findsOneWidget);
    await app.close();
  });

  appTest('there is no info about messages of others', (tester) async {
    final app = await startApp(tester, at: _naina);
    await tester.longPress(find.text('Bring tea').last);
    await app.settle(500);
    expect(find.text('Reply'), findsOneWidget);
    expect(find.text('Info'), findsNothing);
    await app.close();
  });

  appTest('react, edit, reply, forward and delete', (tester) async {
    final app = await startApp(tester, at: _naina);
    await app.write('On my way');
    await app.act('Bring tea', '❤️');
    expect(find.text('❤️'), findsOneWidget);
    await tester.tap(find.text('❤️'));
    await app.settle(500);
    expect(find.text('Tap to remove'), findsOneWidget);
    await tester.tap(find.text('Tap to remove'));
    await app.settle(500);
    expect(find.text('❤️'), findsNothing);

    await app.act('On my way', 'Edit');
    await tester.enterText(find.byType(TextField), 'Almost there');
    await tester.pump();
    await tester.tap(find.byTooltip('Save edit'));
    await app.settle(500);
    expect(find.text('Almost there'), findsOneWidget);
    expect(find.textContaining('Edited'), findsOneWidget);

    await app.act('Bring tea', 'Reply');
    expect(find.text('Replying to Naina Rao'), findsOneWidget);
    await app.write('Sure');
    expect(find.text('Bring tea'), findsNWidgets(2));

    await app.act('Almost there', 'Forward');
    expect(find.text('Omar Farooq'), findsNothing, reason: 'not a friend');
    await tester.tap(find.text('Naina Rao').last);
    await tester.pump();
    await tester.tap(find.text('Forward to 1'));
    await app.settle(600);
    expect(app.messages.last.isForwarded, isTrue);
    expect(find.text('Forwarded'), findsOneWidget);

    await app.act('Sure', 'Delete for everyone');
    await tester.tap(find.text('Delete'));
    await app.settle(500);
    expect(find.text('This message was deleted'), findsOneWidget);

    await app.act('Bring tea', 'Delete for me');
    await tester.tap(find.text('Delete'));
    await app.settle(500);
    expect(find.text('Bring tea'), findsNothing);
    expect(app.backend.chats.stored('c-naina')[2].text, 'Bring tea');
    expect(tester.takeException(), isNull);
    await app.close();
  });

  appTest('a failed edit comes back', (tester) async {
    final app = await startApp(tester, at: _naina);
    await app.write('First');
    app.backend.chats.failure = AppErrorType.editExpired;
    await app.act('First', 'Edit');
    await tester.enterText(find.byType(TextField), 'Second');
    await tester.pump();
    await tester.tap(find.byTooltip('Save edit'));
    await app.settle(500);
    expect(find.text('First'), findsOneWidget);
    expect(find.text(AppErrorType.editExpired.message), findsOneWidget);
    await app.close();
  });

  appTest('changes by the other person arrive', (tester) async {
    final app = await startApp(tester, at: _naina);
    final server = app.backend.chats;
    final hers = server.messages('p-naina');
    final last = server.stored('c-naina').last;
    hers.edit(last.id, 'Bring coffee').ignore();
    await app.settle(500);
    expect(find.text('Bring coffee'), findsOneWidget);
    hers.react(server.stored('c-naina').first.id, '👍').ignore();
    await app.settle(500);
    expect(find.text('👍'), findsOneWidget);
    hers.deleteForEveryone(last.id).ignore();
    await app.settle(500);
    expect(find.text('Bring coffee'), findsNothing);
    expect(find.text('This message was deleted'), findsOneWidget);
    await app.close();
  });

  appTest('messages wait for the connection, in order, once', (tester) async {
    final app = await startApp(tester, at: _naina);
    final server = app.backend.chats..failure = AppErrorType.network;
    await app.write('One');
    await app.write('Two');
    expect(find.text('Two'), findsOneWidget);
    expect(server.stored('c-naina'), hasLength(3));
    server
      ..failure = null
      ..lostAnswers = 1
      ..write('c-naina', 'p-naina', 'Missed this')
      ..reconnect('u1');
    await app.settle(3000);
    expect(
      [for (final m in server.stored('c-naina').skip(3)) m.text],
      ['Missed this', 'One', 'Two'],
    );
    expect(find.text('Missed this'), findsOneWidget);
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    expect(server.sends, 3, reason: 'the lost answer was asked again');
    await app.close();
  });

  appTest('a refused message can be sent again or dropped', (tester) async {
    final app = await startApp(tester, at: _naina);
    app.backend.chats.failure = AppErrorType.messageLimit;
    await app.write('Quick');
    expect(
      find.textContaining(AppErrorType.messageLimit.message),
      findsOneWidget,
    );
    app.backend.chats.failure = null;
    await tester.tap(find.text('Quick'));
    await app.settle(500);
    await tester.tap(find.text('Send again'));
    await app.settle(500);
    expect(app.messages.last.isSaved, isTrue);

    app.backend.chats.failure = AppErrorType.messageLimit;
    await app.write('Never mind');
    await tester.tap(find.text('Never mind'));
    await app.settle(500);
    await tester.tap(find.text('Discard'));
    await app.settle(500);
    expect(find.text('Never mind'), findsNothing);
    await app.close();
  });

  appTest('leaving the chat does not stop a message', (tester) async {
    final app = await startApp(tester, at: _naina);
    app.backend.chats.failure = AppErrorType.network;
    await app.write('Still coming');
    await app.go(AppRoutes.chats);
    app.backend.chats.failure = null;
    app.backend.chats.reconnect('u1');
    await app.settle(1000);
    expect(app.backend.chats.stored('c-naina').last.text, 'Still coming');
    expect(find.text('Still coming'), findsOneWidget);
    await app.close();
  });

  appTest('typing is shown, forgotten, and sent sparingly', (tester) async {
    final app = await startApp(tester, at: _naina);
    final line = app.backend.chats.typing[('u1', 'c-naina')]!;
    line.signals.add(true);
    await app.settle(200);
    expect(find.text('Typing…'), findsOneWidget);
    await app.settle(6200);
    expect(find.text('Typing…'), findsNothing);
    await tester.enterText(find.byType(TextField), 'H');
    await tester.enterText(find.byType(TextField), 'He');
    await tester.enterText(find.byType(TextField), 'Hey');
    expect(line.sent, [true]);
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    expect(line.sent, [true, false]);
    await app.go(AppRoutes.chats);
    expect(line.isClosed, isTrue);
    await app.close();
  });

  appTest('an unfriend makes the chat read-only', (tester) async {
    final app = await startApp(tester, at: _naina);
    expect(find.byType(TextField), findsOneWidget);
    app.backend.people.friendships.clear();
    app.backend.chats.reconnect('u1');
    await app.settle(500);
    expect(find.text('You can only write to friends.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Bring tea'), findsOneWidget);
    expect(app.backend.chats.typing[('u1', 'c-naina')]!.isClosed, isTrue);
    await tester.longPress(find.text('Bring tea'));
    await app.settle(500);
    expect(find.text('Reply'), findsNothing);
    expect(find.text('Copy'), findsOneWidget);
    await app.close();
  });

  appTest('a first message to a friend from Contacts', (tester) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    app.backend.people.friendships.add(('p-omar', 'u1'));
    app.backend.people.friendships.add(('p-sana', 'u1'));
    app.backend.people.pending.clear();
    app.backend.people.signal('u1');
    await app.go(AppRoutes.user('p-sana'));
    await tester.tap(find.text('Message'));
    await app.settle();
    expect(app.location, AppRoutes.chat('c-p-sana'));
    expect(find.text('Start the conversation'), findsOneWidget);
    await app.write('Hello Sana');
    await app.go(AppRoutes.chats);
    expect(find.text('Hello Sana'), findsOneWidget);
    await app.close();
  });

  appTest('old pages load, and new messages do not move them', (tester) async {
    final backend = TestBackend();
    for (var i = 0; i < 150; i++) {
      backend.chats.write('c-naina', i.isEven ? 'u1' : 'p-naina', 'Line $i');
    }
    final app = await startApp(tester, at: _naina, backend: backend);
    expect(app.messages, hasLength(40));
    expect(find.text('Line 149'), findsOneWidget);
    final list = find.byType(CustomScrollView).last;
    await tester.drag(list, const Offset(0, 3000));
    await app.settle(800);
    expect(app.messages.length, greaterThan(40));
    await tester.drag(list, const Offset(0, 300));
    await app.settle(800);
    final visible = find.textContaining('Line ').evaluate().first;
    final text = (visible.widget as Text).data!;
    final before = tester.getTopLeft(find.text(text));
    backend.chats
      ..write('c-naina', 'p-naina', 'Brand new')
      ..write('c-naina', 'p-naina', 'And newer');
    await app.settle(800);
    expect(tester.getTopLeft(find.text(text)), before);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byTooltip('Go to the newest message'));
    await app.settle(800);
    expect(find.text('And newer').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await app.close();
  });

  appTest('search finds a message and opens the chat there', (tester) async {
    final backend = TestBackend();
    backend.chats.write('c-naina', 'p-naina', 'The secret mango recipe');
    for (var i = 0; i < 90; i++) {
      backend.chats.write('c-naina', 'p-naina', 'Line $i');
    }
    final app = await startApp(tester, at: AppRoutes.chats, backend: backend);
    await tester.enterText(find.byType(TextField), 'mango');
    await app.settle(900);
    expect(find.textContaining('mango recipe'), findsOneWidget);
    await tester.tap(find.textContaining('mango recipe'));
    await app.settle(2000);
    expect(app.location, AppRoutes.chat('c-naina', message: 4));
    expect(find.text('The secret mango recipe').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('More options'));
    await app.settle(400);
    await tester.tap(find.text('Search'));
    await app.settle(600);
    await tester.enterText(find.byType(TextField).last, 'Line 77');
    await app.settle(900);
    await tester.tap(find.textContaining('Line 77', findRichText: true).last);
    await app.settle(900);
    expect(find.text('Line 77').hitTestable(), findsOneWidget);
    await app.close();
  });

  appTest('several messages can be copied and deleted', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final app = await startApp(tester, at: _naina);
    await app.act('Bring tea', 'Select');
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.text('Window seats, both of them'));
    await app.settle(300);
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byTooltip('Copy'));
    await app.settle(300);
    expect(copied, 'Window seats, both of them\nBring tea');
    await app.act('Bring tea', 'Select');
    await tester.tap(find.byTooltip('Delete for me'));
    await app.settle(500);
    await tester.tap(find.text('Delete'));
    await app.settle(500);
    expect(app.messages, hasLength(2));
    await app.close();
  });

  appTest('clearing a chat keeps it in the list', (tester) async {
    final app = await startApp(tester, at: _naina);
    await tester.tap(find.byTooltip('More options'));
    await app.settle(400);
    await tester.tap(find.text('Clear chat'));
    await app.settle(500);
    await tester.tap(find.text('Clear chat').last);
    await app.settle(800);
    expect(find.text('Start the conversation'), findsOneWidget);
    expect(app.backend.chats.stored('c-naina'), hasLength(3));
    await app.go(AppRoutes.chats);
    expect(find.text('Naina Rao'), findsWidgets);
    expect(find.text('No messages'), findsOneWidget);
    await app.close();
  });

  appTest('a deleted chat leaves the list until the next message', (
    tester,
  ) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    bool isListed() => app.container
        .read(chatRowsProvider(false))
        .any((chat) => chat.id == 'c-omar');
    Future<void> delete(String answer) async {
      await tester.longPress(find.text('Omar Farooq'));
      await app.settle(500);
      await tester.tap(find.text('Delete chat'));
      await app.settle(500);
      await tester.tap(find.text(answer).last);
      await app.settle(800);
    }

    await delete('Cancel');
    expect(isListed(), isTrue);
    await delete('Delete chat');
    expect(isListed(), isFalse);
    expect(find.text('Thanks for the notes'), findsNothing);
    expect(app.backend.chats.stored('c-omar'), hasLength(1));

    app.backend.chats.write('c-omar', 'p-omar', 'One more thing');
    await app.settle(600);
    expect(isListed(), isTrue);
    expect(find.text('One more thing'), findsOneWidget);
    await app.go(AppRoutes.chat('c-omar'));
    expect(find.text('Thanks for the notes'), findsNothing);
    await app.close();
  });

  appTest('a photo is shown first, then uploaded and sent', (tester) async {
    final app = await startApp(tester, at: _naina);
    app.backend.media.files = [
      XFile.fromData(tinyPng, name: 'sky.png', mimeType: 'image/png'),
    ];
    await tester.tap(find.byTooltip('Attach'));
    await app.settle(500);
    await tester.runAsync(() async {
      await tester.tap(find.text('Photos'));
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    await app.settle(500);
    expect(find.text('Send photo'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Evening');
    await tester.tap(find.text('Send'));
    await app.settle(1000);
    final sent = app.backend.chats.stored('c-naina').last;
    expect(sent.type, MessageType.image);
    expect(sent.text, 'Evening');
    expect(sent.media!.path, matches(r'^c-naina/u1/[0-9a-f-]{36}\.png$'));
    expect(sent.media!.width, 1);
    expect(app.backend.chats.files, {sent.media!.path});
    await app.close();
  });

  appTest('right-click opens message actions on desktop', (tester) async {
    final app = await startApp(tester, at: _naina, size: testSizes['desktop']!);
    await tester.tap(
      find.text('Did you book the train?'),
      buttons: kSecondaryButton,
    );
    await app.settle(600);
    expect(find.text('Delete for me'), findsOneWidget);
    expect(find.text('Delete for everyone'), findsNothing, reason: 'too old');
    expect(find.text('Edit'), findsNothing);
    await app.close();
  });

  test('files are judged by their content, not their name', () {
    Uint8List bytes(List<int> start) => Uint8List(64)..setAll(0, start);
    String read(MessageType type, List<int> start, [String name = '']) =>
        MediaRules.requireMime(type, bytes(start), fileName: name);
    Matcher refuses(AppErrorType type) => throwsA(AppException(type));

    expect(
      read(MessageType.document, '%PDF'.codeUnits, 'a.pdf'),
      'application/pdf',
    );
    expect(
      () => read(MessageType.document, 'MZ'.codeUnits, 'a.pdf'),
      refuses(AppErrorType.fileInvalid),
    );
    expect(
      () => read(MessageType.document, 'MZ'.codeUnits, 'a.exe'),
      refuses(AppErrorType.fileInvalid),
    );
    expect(
      read(MessageType.video, [0, 0, 0, 32, ...'ftypisom'.codeUnits]),
      'video/mp4',
    );
    expect(read(MessageType.voice, [0x1A, 0x45, 0xDF, 0xA3]), 'audio/webm');
    expect(
      () => MediaRules.requireMime(
        MessageType.image,
        Uint8List(MediaRules.maxBytes + 1),
      ),
      refuses(AppErrorType.fileTooLarge),
    );
  });
}
