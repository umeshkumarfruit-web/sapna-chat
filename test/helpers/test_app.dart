import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/app.dart';
import 'package:sapna_chat/core/config/supabase_config.dart';
import 'package:sapna_chat/core/router/app_router.dart';
import 'package:sapna_chat/features/authentication/data/auth_repository.dart';
import 'package:sapna_chat/features/authentication/providers/auth_provider.dart';
import 'package:sapna_chat/features/blocked_users/data/blocked_user_repository.dart';
import 'package:sapna_chat/features/calls/data/call_repository.dart';
import 'package:sapna_chat/features/calls/services/call_peer.dart';
import 'package:sapna_chat/features/calls/services/call_platform.dart';
import 'package:sapna_chat/features/calls/services/call_ringer.dart';
import 'package:sapna_chat/features/chats/data/chat_repository.dart';
import 'package:sapna_chat/features/contacts/data/contact_repository.dart';
import 'package:sapna_chat/features/friend_requests/data/friend_request_repository.dart';
import 'package:sapna_chat/features/media_sharing/data/chat_media_repository.dart';
import 'package:sapna_chat/features/messages/data/message_repository.dart';
import 'package:sapna_chat/features/notifications/push_service.dart';
import 'package:sapna_chat/features/presence/data/presence_repository.dart';
import 'package:sapna_chat/features/profile/data/profile_repository.dart';
import 'package:sapna_chat/features/settings/data/settings_repository.dart';
import 'package:sapna_chat/features/stories/data/story_repository.dart';
import 'package:sapna_chat/features/user_search/data/user_search_repository.dart';
import 'package:sapna_chat/providers/app_providers.dart';
import 'package:sapna_chat/services/media_service.dart';
import 'package:sapna_chat/services/supabase_service.dart';

import 'fake_calls.dart';
import 'fake_chats.dart';
import 'fake_people.dart';
import 'fake_push.dart';
import 'fake_stories.dart';
import 'fakes.dart';

/// The screen sizes the app is checked on.
const Map<String, Size> testSizes = {
  'small phone': Size(320, 568),
  'phone': Size(390, 844),
  'tablet': Size(834, 1112),
  'desktop': Size(1440, 900),
};

/// A real 1x1 PNG.
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

class FakeMedia extends MediaService {
  FakeMedia(this.photo);

  Uint8List photo;

  /// What the pickers for photos, videos and documents return.
  List<XFile> files = const [];

  @override
  Future<List<XFile>> pickPhotos() async => files;

  @override
  Future<MediaResult> pick(ImageSource source) async =>
      MediaResult(bytes: photo);
}

/// Like [testWidgets]. In a browser the engine's own accessibility tree would
/// send focus events back into the test, so semantics stay off there.
void appTest(String description, WidgetTesterCallback body) =>
    testWidgets(description, body, semanticsEnabled: !kIsWeb);

class TestBackend {
  TestBackend({
    bool signedIn = true,
    FakeProfiles? profiles,
    FakePeople? people,
    this.problem,
    this.phoneLogin = true,
  }) : auth = FakeAuth(user: signedIn ? FakeAuth.aarav : null),
       profiles = profiles ?? FakeProfiles(),
       people = people ?? FakePeople.sample();

  final FakeAuth auth;
  final FakeProfiles profiles;
  final FakePeople people;
  late final FakeChats chats = FakeChats.sample(people);
  late final FakeCalls calls = FakeCalls.sample(people);
  final FakeRinger ringer = FakeRinger();
  bool isPhoneLocked = false;
  final FakeSettings settings = FakeSettings();
  final FakePresence presence = FakePresence();
  late final FakeStories stories = FakeStories.sample(people);
  final FakePush push = FakePush();
  final FakePushTokens pushTokens = FakePushTokens();
  final FakeMedia media = FakeMedia(tinyPng);
  final ConfigurationProblem? problem;
  final bool phoneLogin;

  ProviderContainer container() => ProviderContainer(
    overrides: [
      configurationProblemProvider.overrideWithValue(problem),
      phoneLoginProvider.overrideWithValue(phoneLogin),
      authRepositoryProvider.overrideWithValue(auth),
      profileRepositoryProvider.overrideWithValue(profiles),
      settingsRepositoryProvider.overrideWithValue(settings),
      presenceRepositoryProvider.overrideWithValue(presence),
      mediaServiceProvider.overrideWithValue(media),
      contactRepositoryProvider.overrideWithValue(people.contacts('u1')),
      friendRequestRepositoryProvider.overrideWithValue(people.requests('u1')),
      blockedUserRepositoryProvider.overrideWithValue(people.blocks('u1')),
      userSearchRepositoryProvider.overrideWithValue(people.search('u1')),
      chatRepositoryProvider.overrideWithValue(chats.chats('u1')),
      messageRepositoryProvider.overrideWithValue(chats.messages('u1')),
      chatMediaRepositoryProvider.overrideWithValue(chats.media),
      callRepositoryProvider.overrideWithValue(calls.of('u1')),
      callDeviceProvider.overrideWithValue(calls.devices('u1')),
      storyRepositoryProvider.overrideWithValue(stories),
      pushServiceProvider.overrideWithValue(push),
      pushTokenRepositoryProvider.overrideWithValue(pushTokens),
      callRingerProvider.overrideWithValue(ringer),
      hideBehindLockProvider.overrideWithValue(() async => isPhoneLocked),
      canSwitchSpeakerProvider.overrideWithValue(true),
    ],
  );
}

class TestApp {
  TestApp(this.tester, this.container, this.backend);

  final WidgetTester tester;
  final ProviderContainer container;
  final TestBackend backend;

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
  TestBackend? backend,
  Size size = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final server = backend ?? TestBackend();
  final container = server.container();
  final app = TestApp(tester, container, server);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const SapnaChatApp(),
    ),
  );
  app.router.go(at);
  await app.settle();
  if (theme != ThemeMode.light) {
    container.read(themeModeProvider.notifier).set(theme);
    await app.settle(400);
  }
  return app;
}
