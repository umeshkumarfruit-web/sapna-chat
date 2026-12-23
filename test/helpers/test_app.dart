import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/app.dart';
import 'package:sapna_chat/core/router/app_router.dart';
import 'package:sapna_chat/providers/app_providers.dart';

/// The screen sizes the app is checked on.
const Map<String, Size> testSizes = {
  'small phone': Size(320, 568),
  'phone': Size(390, 844),
  'tablet': Size(834, 1112),
  'desktop': Size(1440, 900),
};

/// Like [testWidgets]. In a browser the engine's own accessibility tree would
/// send focus events back into the test, so semantics stay off there.
void appTest(String description, WidgetTesterCallback body) =>
    testWidgets(description, body, semanticsEnabled: !kIsWeb);

class TestApp {
  TestApp(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);
  String get location => router.state.uri.toString();

  /// Advances past mock delays and transitions. `pumpAndSettle` would wait
  /// forever, because loaders repeat.
  Future<void> settle([int milliseconds = 1600]) async {
    for (var t = 0; t < milliseconds; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> go(String route) async {
    router.go(route);
    await settle();
  }

  /// Unmounts everything so that no timer outlives the test.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 6));
  }
}

Future<TestApp> startApp(
  WidgetTester tester, {
  required String at,
  Size size = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final container = ProviderContainer();
  container.read(themeModeProvider.notifier).set(theme);
  final app = TestApp(tester, container);
  app.router.go(at);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const SapnaChatApp(),
    ),
  );
  await app.settle();
  return app;
}
