import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/models/call_model.dart';

import 'helpers/test_app.dart';

/// Each location with a text that must be on it.
final Map<String, String> _routes = {
  AppRoutes.onboarding: 'Connect with people',
  AppRoutes.login: 'Welcome back',
  AppRoutes.signup: 'Create your account',
  AppRoutes.phone: 'Your mobile number',
  AppRoutes.otp: 'Enter the code',
  AppRoutes.profileSetup: 'Set up your profile',
  AppRoutes.usernameSetup: 'Choose a username',
  AppRoutes.chats: 'Ananya Iyer',
  AppRoutes.chat('ananya'): 'Perfect, you only missed Zoya.',
  AppRoutes.chat('trek'): 'Two pairs of socks. Trust me.',
  AppRoutes.updates: 'My story',
  AppRoutes.calls: 'Outgoing',
  AppRoutes.contacts: 'My contacts',
  AppRoutes.archived: 'Dev Patel',
  AppRoutes.user('tara'): 'Tara Joshi',
  AppRoutes.story('ananya'): 'ananya.iyer',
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
  AppRoutes.settingsAccount: 'Change password',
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
  AppRoutes.chat('nobody'): 'Chat not found',
  AppRoutes.user('nobody'): 'Person not found',
};

void main() {
  for (final MapEntry(key: sizeName, value: size) in testSizes.entries) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      appTest('every route fits a $sizeName in ${theme.name} mode', (
        tester,
      ) async {
        final app = await startApp(
          tester,
          at: AppRoutes.login,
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
