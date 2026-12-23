import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/config/supabase_config.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/authentication/providers/auth_provider.dart';
import 'package:sapna_chat/features/profile/providers/profile_provider.dart';
import 'package:sapna_chat/models/call_model.dart';

import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

/// Each location with a text that must be on it.
final Map<String, String> _routes = {
  AppRoutes.chats: 'Naina Rao',
  AppRoutes.chat('c-naina'): 'Window seats, both of them',
  AppRoutes.chat('c-omar'): 'You can only write to friends.',
  AppRoutes.updates: 'My story',
  AppRoutes.calls: 'Outgoing',
  AppRoutes.contacts: 'My contacts',
  AppRoutes.archived: 'Leela Menon',
  AppRoutes.findPeople: 'Who are you looking for?',
  AppRoutes.user('tara'): 'Tara Joshi',
  AppRoutes.user('p-naina'): 'Remove friend',
  AppRoutes.user('p-rohan'): 'Accept request',
  AppRoutes.user('p-leela'): 'Cancel request',
  AppRoutes.user('p-omar'): 'Add friend',
  AppRoutes.user('p-vikram'): 'Unblock',
  AppRoutes.story('ananya'): 'ananya_iyer',
  AppRoutes.story('me'): '4 views',
  AppRoutes.storyCreate: 'New story',
  AppRoutes.storyText: 'Write something',
  AppRoutes.call('kabir', CallType.audio): 'Speaker',
  AppRoutes.call('kabir', CallType.video): 'Flip',
  AppRoutes.call('kabir', CallType.audio, incoming: true): 'Accept',
  AppRoutes.call('kabir', CallType.video, incoming: true): 'Decline',
  AppRoutes.profile: 'My profile',
  AppRoutes.profileEdit: 'Edit profile',
  AppRoutes.settings: 'Account information',
  AppRoutes.settingsAccount: 'Signed-in devices',
  AppRoutes.settingsPrivacy: 'Read receipts',
  AppRoutes.settingsBlocked: 'Vikram Singh',
  AppRoutes.settingsWallpaper: 'Dream stars',
  AppRoutes.settingsHistory: 'Clear all messages',
  AppRoutes.settingsArchive: 'Keep chats archived',
  AppRoutes.settingsNotifications: 'Vibrate',
  AppRoutes.settingsAppearance: 'Device',
  AppRoutes.settingsHelp: 'Common questions',
  AppRoutes.settingsAbout: 'About Sapna Chat',
  AppRoutes.settingsDelete: 'This cannot be undone',
  '/nowhere': 'Page not found',
  AppRoutes.chat('nobody'): AppErrorType.conversationUnavailable.message,
  AppRoutes.user('nobody'): 'Person not found',
};

/// Pages outside the signed-in app, each with the state that opens it.
final Map<String, (String, TestBackend Function())> _gates = {
  AppRoutes.onboarding: ('Connect with people', _signedOut),
  AppRoutes.login: ('Welcome back', _signedOut),
  AppRoutes.signup: ('Create your account', _signedOut),
  AppRoutes.otp: ('Enter the code', _signedOut),
  AppRoutes.profileSetup: ('Set up your profile', _unfinished),
  AppRoutes.usernameSetup: ('Choose a username', _unfinished),
  AppRoutes.setupRequired: (
    'Connect Supabase',
    () => TestBackend(problem: ConfigurationProblem.secretKey),
  ),
  AppRoutes.profileUnavailable: (
    'We could not load your account',
    () => TestBackend(
      profiles: FakeProfiles()..fetchFailure = AppErrorType.network,
    ),
  ),
};

TestBackend _signedOut() => TestBackend(signedIn: false);
TestBackend _unfinished() =>
    TestBackend(profiles: FakeProfiles(user: FakeProfiles.unfinished));

Future<void> _openGates(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
}) async {
  for (final MapEntry(key: route, value: (text, backend)) in _gates.entries) {
    final app = await startApp(
      tester,
      at: route,
      size: size,
      theme: theme,
      backend: backend(),
    );
    if (route == AppRoutes.otp) {
      final codes = app.container.read(codeRequestProvider.notifier);
      unawaited(codes.send('+915550100001', isNewAccount: false));
      await app.settle(500);
      await app.go(route);
    }
    if (route == AppRoutes.usernameSetup) {
      final drafts = app.container.read(profileDraftProvider.notifier);
      await drafts.save(name: 'Asha Iyer', bio: 'Hello');
      await app.go(route);
    }
    expect(tester.takeException(), isNull, reason: '$route at $size');
    expect(find.text(text), findsWidgets, reason: route);
    await app.close();
  }
}

void main() {
  for (final MapEntry(key: sizeName, value: size) in testSizes.entries) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      appTest('every route fits a $sizeName in ${theme.name} mode', (
        tester,
      ) async {
        final app = await startApp(
          tester,
          at: AppRoutes.chats,
          size: size,
          theme: theme,
        );
        for (final MapEntry(key: route, value: text) in _routes.entries) {
          await app.go(route);
          expect(
            tester.takeException(),
            isNull,
            reason: '$route on $sizeName, ${theme.name}',
          );
          expect(find.text(text), findsWidgets, reason: route);
        }
        await app.close();
      });
    }
  }

  for (final MapEntry(key: name, value: size) in testSizes.entries) {
    appTest('sign-in pages fit a $name in both themes', (tester) async {
      await _openGates(tester, size: size);
      await _openGates(tester, size: size, theme: ThemeMode.dark);
    });
  }

  appTest('sign-in pages survive 1.6x text on a phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await _openGates(tester);
  });

  appTest('main screens survive 1.6x text on a phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    final app = await startApp(tester, at: AppRoutes.chats);
    final broken = <String>[];
    for (final route in _routes.keys) {
      await app.go(route);
      if (tester.takeException() != null) broken.add(route);
    }
    expect(broken, isEmpty);
    await app.close();
  });
}
