import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/stories/controllers/stories_controller.dart';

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
    await tester.tap(find.text('Naina Rao'));
    await app.settle();
    expect(find.text('Contacts'), findsNothing);
    expect(find.byTooltip('Back to chats'), findsOneWidget);
    tester.view.physicalSize = const Size(1000, 800);
    await app.settle();
    expect(find.byTooltip('Back to chats'), findsNothing);
    expect(find.text('Omar Farooq'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
