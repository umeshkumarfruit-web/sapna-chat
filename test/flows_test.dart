import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/router/app_routes.dart';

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
}
