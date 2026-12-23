import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/chats/controllers/chats_controller.dart';
import 'package:sapna_chat/features/contacts/controllers/contacts_controller.dart';
import 'package:sapna_chat/features/stories/controllers/stories_controller.dart';
import 'package:sapna_chat/models/contact_model.dart';

import 'helpers/test_app.dart';

void main() {
  appTest('bottom bar opens all four sections on a phone', (tester) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    for (final (label, route) in const [
      ('Updates', AppRoutes.updates),
      ('Calls', AppRoutes.calls),
      ('Contacts', AppRoutes.contacts),
      ('Chats', AppRoutes.chats),
    ]) {
      await tester.tap(find.text(label).last);
      await app.settle();
      expect(app.location, route);
    }
    await app.close();
  });

  appTest('phone chat is full screen, tablet keeps the list', (tester) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    expect(find.text('Contacts'), findsOneWidget);
    await tester.tap(find.text('Kabir Malhotra'));
    await app.settle();
    expect(find.text('Contacts'), findsNothing);
    expect(find.byTooltip('Back to chats'), findsOneWidget);
    tester.view.physicalSize = const Size(1000, 800);
    await app.settle();
    expect(find.byTooltip('Back to chats'), findsNothing);
    expect(find.text('Triund Trek 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await app.close();
  });

  appTest('chat search and filters use local data', (tester) async {
    final app = await startApp(tester, at: AppRoutes.chats);
    await tester.enterText(find.byType(TextField), 'socks');
    await app.settle(300);
    expect(find.textContaining('No chat or message matches'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zoya');
    await app.settle(300);
    expect(find.text('Zoya Khan'), findsOneWidget);
    expect(find.text('Kabir Malhotra'), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await app.settle(300);
    await tester.tap(find.text('Groups'));
    await app.settle(300);
    expect(find.text('Hostel Block C'), findsOneWidget);
    expect(find.text('Meera Nair'), findsNothing);
    await app.close();
  });

  appTest('send, react, edit, reply, forward and delete a message', (
    tester,
  ) async {
    final app = await startApp(tester, at: AppRoutes.chat('kabir'));
    expect(
      app.container.read(chatProvider('kabir'))?.unreadCount,
      0,
      reason: 'opening a chat reads it',
    );
    await tester.enterText(find.byType(TextField), 'On my way');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await app.settle(600);
    expect(find.text('On my way'), findsOneWidget);

    Future<void> act(String message, String action) async {
      await tester.longPress(find.text(message));
      await app.settle(600);
      await tester.tap(find.text(action).last);
      await app.settle(600);
    }

    await act('On my way', '❤️');
    expect(find.text('❤️'), findsOneWidget);

    await act('On my way', 'Edit');
    await tester.enterText(find.byType(TextField), 'Almost there');
    await tester.pump();
    await tester.tap(find.byTooltip('Save edit'));
    await app.settle(600);
    expect(find.text('Almost there'), findsOneWidget);
    expect(find.textContaining('Edited'), findsOneWidget);

    await act('Toss at 6:30. Ground opens at 5.', 'Reply');
    expect(find.text('Replying to Kabir Malhotra'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Perfect');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await app.settle(600);
    expect(find.text('Toss at 6:30. Ground opens at 5.'), findsNWidgets(2));

    await act('Almost there', 'Forward');
    await tester.tap(find.text('Ananya Iyer').last);
    await tester.pump();
    await tester.tap(find.text('Forward to 1'));
    await app.settle(600);
    expect(
      app.container.read(messagesProvider('ananya')).last.isForwarded,
      isTrue,
    );

    await act('Almost there', 'Delete for everyone');
    await tester.tap(find.text('Delete'));
    await app.settle(600);
    expect(find.text('This message was deleted'), findsOneWidget);

    await act('Perfect', 'Delete for me');
    await tester.tap(find.text('Delete'));
    await app.settle(600);
    expect(find.text('Perfect'), findsNothing);
    expect(tester.takeException(), isNull);
    await app.close();
  });

  appTest('right-click opens message actions on desktop', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.chat('kabir'),
      size: testSizes['desktop']!,
    );
    await tester.tap(
      find.text('What time is the match?'),
      buttons: kSecondaryButton,
    );
    await app.settle(600);
    expect(find.text('Delete for everyone'), findsOneWidget);
    await app.close();
  });

  appTest('stories advance on tap and are marked viewed', (tester) async {
    final app = await startApp(tester, at: AppRoutes.updates);
    await app.go(AppRoutes.story('ananya'));
    expect(find.text('Rooftop season is here'), findsOneWidget);
    await tester.tapAt(const Offset(330, 400));
    await app.settle(500);
    expect(find.textContaining('Kite count'), findsOneWidget);
    await tester.tap(find.byTooltip('Like'));
    await app.settle(300);
    expect(find.byTooltip('Unlike'), findsOneWidget);
    await tester.tapAt(const Offset(30, 400));
    await app.settle(500);
    expect(find.text('Rooftop season is here'), findsOneWidget);
    final group = app.container
        .read(storiesProvider)
        .value!
        .firstWhere((g) => g.userId == 'ananya');
    expect(group.seenCount, 2);
    await app.close();
  });

  appTest('a text story appears under My story', (tester) async {
    final app = await startApp(tester, at: AppRoutes.updates);
    await app.go(AppRoutes.storyText);
    await tester.enterText(find.byType(TextField), 'Hello from the terrace');
    await tester.pump();
    await tester.tap(find.text('Share'));
    await app.settle();
    expect(find.textContaining('2 stories'), findsOneWidget);
    await app.close();
  });

  appTest('accept, reject and send friend requests', (tester) async {
    final app = await startApp(tester, at: AppRoutes.contacts);
    ContactStatus status(String id) => app.container
        .read(contactsProvider)
        .value!
        .firstWhere((c) => c.user.id == id)
        .status;
    await tester.tap(find.text('Requests (2)'));
    await app.settle(600);
    await tester.tap(find.byTooltip('Reject Vikram'));
    await tester.pump();
    await tester.tap(find.text('Accept'));
    await app.settle(600);
    expect(status('tara'), ContactStatus.friend);
    expect(status('vikram'), ContactStatus.none);
    expect(find.text('No pending requests'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '00182');
    await app.settle(300);
    expect(find.text('Nikhil Rao'), findsOneWidget, reason: 'found by number');
    await tester.tap(find.text('Add friend'));
    await app.settle(300);
    expect(status('nikhil'), ContactStatus.requestSent);
    await app.close();
  });

  appTest('call controls toggle and End leaves the screen', (tester) async {
    final app = await startApp(tester, at: AppRoutes.calls);
    await tester.tap(find.byTooltip('Call Kabir').first);
    await app.settle();
    await tester.tap(find.text('Mute'));
    await app.settle(300);
    expect(find.text('Unmute'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.call_end_rounded));
    await app.settle();
    expect(app.location, AppRoutes.calls);
    await app.close();
  });
}
