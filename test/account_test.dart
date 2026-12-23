import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sapna_chat/core/config/supabase_config.dart';
import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/router/app_routes.dart';
import 'package:sapna_chat/features/authentication/providers/auth_provider.dart';
import 'package:sapna_chat/features/presence/providers/presence_provider.dart';
import 'package:sapna_chat/features/presence/widgets/connection_banner.dart';
import 'package:sapna_chat/features/profile/providers/profile_provider.dart';
import 'package:sapna_chat/models/user_presence_model.dart';
import 'package:sapna_chat/models/user_settings_model.dart';
import 'package:sapna_chat/providers/app_providers.dart';

import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

void main() {
  appTest('splash leads to onboarding, then login', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.splash,
      backend: TestBackend(signedIn: false),
    );
    await app.settle(1500);
    expect(find.text('Connect with people'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Next'));
      await app.settle(900);
    }
    await tester.tap(find.text('Get Started'));
    await app.settle(900);
    expect(find.text('Welcome back'), findsOneWidget);
    await app.close();
  });

  appTest('a saved session skips login', (tester) async {
    final app = await startApp(tester, at: AppRoutes.splash);
    await app.settle(1500);
    expect(app.location, AppRoutes.chats);
    await app.close();
  });

  appTest('a signed-out visitor cannot open the app', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.settings,
      backend: TestBackend(signedIn: false),
    );
    for (final route in [
      AppRoutes.chats,
      AppRoutes.chat('c-naina'),
      AppRoutes.profile,
      AppRoutes.profileSetup,
      AppRoutes.otp,
    ]) {
      await app.go(route);
      expect(app.location, AppRoutes.login, reason: route);
    }
    await app.close();
  });

  appTest('without keys there is no way past the setup screen', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.login,
      backend: TestBackend(problem: ConfigurationProblem.missing),
    );
    for (final route in [AppRoutes.chats, AppRoutes.login]) {
      await app.go(route);
      expect(app.location, AppRoutes.setupRequired);
    }
    expect(find.text('Connect Supabase'), findsOneWidget);
    await app.close();
  });

  appTest('Google alone signs in, and the email stands in for a number', (
    tester,
  ) async {
    final app = await startApp(
      tester,
      at: AppRoutes.login,
      backend: TestBackend(signedIn: false, phoneLogin: false),
    );
    expect(find.text('Mobile number'), findsNothing);
    expect(find.text('Privacy policy'), findsOneWidget);
    app.backend.auth.failure = AppErrorType.signInFailed;
    await tester.tap(find.text('Continue with Google'));
    await app.settle(300);
    expect(find.text(AppErrorType.signInFailed.message), findsOneWidget);
    app.backend.auth.failure = null;
    await tester.tap(find.text('Continue with Google'));
    await app.settle();
    expect(app.location, AppRoutes.chats);
    for (final route in [AppRoutes.profile, AppRoutes.settingsAccount]) {
      await app.go(route);
      expect(find.text('aarav@example.com'), findsOneWidget, reason: route);
    }
    await app.go(AppRoutes.settingsPrivacy);
    expect(find.text('Find me by mobile number'), findsNothing);
    await app.close();
  });

  appTest('a new Google account accepts the terms first', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.signup,
      backend: TestBackend(signedIn: false, phoneLogin: false),
    );
    await tester.tap(find.text('Continue with Google'));
    await app.settle(300);
    expect(app.container.read(authProvider).isSignedIn, isFalse);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Continue with Google'));
    await app.settle();
    expect(app.container.read(authProvider).isSignedIn, isTrue);
    await app.close();
  });

  appTest('login refuses unknown numbers and wrong codes', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.login,
      backend: TestBackend(signedIn: false),
    );
    final phone = find.byType(TextField);
    await tester.enterText(phone, '555');
    await tester.tap(find.text('Send code'));
    await app.settle(300);
    expect(find.text('Enter a 10-digit mobile number'), findsOneWidget);

    await tester.enterText(phone, '5550100009');
    await tester.tap(find.text('Send code'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await app.settle();
    expect(find.text(AppErrorType.accountNotFound.message), findsOneWidget);
    expect(app.location, AppRoutes.login);

    // A leading zero is how people write the number at home.
    await tester.enterText(phone, '05550100001');
    await tester.tap(find.text('Send code'));
    await app.settle();
    expect(app.backend.auth.requested, ['+915550100001']);
    expect(find.textContaining('+915550100001'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '111111');
    await app.settle();
    expect(find.text(AppErrorType.otpInvalid.message), findsOneWidget);
    expect(app.location, AppRoutes.otp);
    expect(app.container.read(authProvider).isSignedIn, isFalse);

    await tester.enterText(find.byType(TextField), FakeAuth.code);
    await app.settle();
    expect(app.location, AppRoutes.chats);
    await app.close();
  });

  appTest('sending errors are shown, and resend waits', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.login,
      backend: TestBackend(signedIn: false),
    );
    app.backend.auth.failure = AppErrorType.rateLimited;
    await tester.enterText(find.byType(TextField), '5550100001');
    await tester.tap(find.text('Send code'));
    await app.settle();
    expect(find.text(AppErrorType.rateLimited.message), findsOneWidget);
    app.backend.auth.failure = null;
    await tester.tap(find.text('Send code'));
    await app.settle();
    final resend = tester.widget<TextButton>(
      find.ancestor(
        of: find.textContaining('Resend code in'),
        matching: find.byType(TextButton),
      ),
    );
    expect(resend.onPressed, isNull);
    await app.close();
  });

  appTest('a profile works without a picture', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.profileSetup,
      backend: TestBackend(
        profiles: FakeProfiles(user: FakeProfiles.unfinished),
        phoneLogin: false,
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'Naina Rao');
    await tester.enterText(find.byType(TextField).last, 'New here');
    await tester.tap(find.text('Continue'));
    await app.settle();
    expect(app.location, AppRoutes.usernameSetup);
    await tester.tap(find.text('@naina_rao'));
    await app.settle(800);
    await tester.tap(find.text('Start chatting'));
    await app.settle();
    expect(app.location, AppRoutes.chats);
    await app.close();
  });

  appTest('registration sets up a complete profile', (tester) async {
    final app = await startApp(
      tester,
      at: AppRoutes.signup,
      backend: TestBackend(
        signedIn: false,
        profiles: FakeProfiles(user: FakeProfiles.unfinished),
      ),
    );
    await tester.enterText(find.byType(TextField), '5550100009');
    await tester.tap(find.text('Create account'));
    await app.settle(500);
    expect(app.backend.auth.requested, isEmpty, reason: 'terms come first');
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Create account'));
    await app.settle();
    await tester.enterText(find.byType(TextField), FakeAuth.code);
    await app.settle();
    expect(app.location, AppRoutes.profileSetup);

    // Chats stay closed until setup is finished.
    await app.go(AppRoutes.chats);
    expect(app.location, AppRoutes.profileSetup);
    await app.go(AppRoutes.usernameSetup);
    expect(app.location, AppRoutes.profileSetup);

    await tester.tap(find.text('Continue'));
    await app.settle(300);
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Write a few words'), findsOneWidget);

    await tester.tap(find.byTooltip('Change profile picture'));
    await app.settle(500);
    await tester.tap(find.text('Choose from gallery'));
    await app.settle(500);
    await tester.enterText(find.byType(TextField).first, 'Naina Rao');
    await tester.enterText(find.byType(TextField).last, 'New here');
    await tester.tap(find.text('Continue'));
    await app.settle();
    expect(app.location, AppRoutes.usernameSetup);

    await tester.enterText(find.byType(TextField), 'Kabir');
    await app.settle(800);
    expect(find.text(AppErrorType.usernameTaken.message), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'admin');
    await app.settle(800);
    expect(find.text(AppErrorType.usernameReserved.message), findsOneWidget);

    // Free while typing, but someone else is faster.
    app.backend.profiles.saveFailure = AppErrorType.usernameTaken;
    await tester.tap(find.text('@naina_rao'));
    await app.settle(800);
    expect(find.text('This username is available'), findsOneWidget);
    await tester.tap(find.text('Start chatting'));
    await app.settle();
    expect(find.text(AppErrorType.usernameTaken.message), findsOneWidget);
    expect(app.location, AppRoutes.usernameSetup);

    app.backend.profiles.saveFailure = null;
    await tester.tap(find.text('Start chatting'));
    await app.settle();
    expect(app.location, AppRoutes.chats);
    final user = app.container.read(currentUserProvider);
    expect(user.name, 'Naina Rao');
    expect(user.username, 'naina_rao');
    expect(user.avatarPath, isNotNull);
    await app.close();
  });

  appTest('a profile that will not load offers another try', (tester) async {
    final profiles = FakeProfiles()..fetchFailure = AppErrorType.network;
    final app = await startApp(
      tester,
      at: AppRoutes.settings,
      backend: TestBackend(profiles: profiles),
    );
    expect(app.location, AppRoutes.profileUnavailable);
    expect(find.text(AppErrorType.network.message), findsOneWidget);
    profiles.fetchFailure = null;
    await tester.tap(find.text('Try again'));
    await app.settle();
    expect(app.location, AppRoutes.chats);
    await app.close();
  });

  appTest('profile edits are saved and shown', (tester) async {
    final app = await startApp(tester, at: AppRoutes.profile);
    await tester.tap(find.text('Edit profile'));
    await app.settle();
    await tester.enterText(find.byType(TextField).first, 'Aarav S. Kumar');
    app.backend.profiles.saveFailure = AppErrorType.network;
    await tester.tap(find.text('Save changes'));
    await app.settle();
    expect(find.text(AppErrorType.network.message), findsOneWidget);
    app.backend.profiles.saveFailure = null;
    await tester.tap(find.text('Save changes'));
    await app.settle();
    expect(find.text('Aarav S. Kumar'), findsOneWidget);
    expect(app.backend.profiles.user.name, 'Aarav S. Kumar');
    await app.close();
  });

  appTest('photo: replace, failed replace and remove', (tester) async {
    final app = await startApp(tester, at: AppRoutes.profile);
    final profiles = app.backend.profiles;
    Future<void> choose(String action) async {
      await tester.tap(find.byTooltip('Change profile picture'));
      await app.settle(500);
      await tester.tap(find.text(action));
      await app.settle(600);
    }

    await choose('Choose from gallery');
    expect(find.text('Profile picture updated.'), findsOneWidget);
    expect(profiles.files, [profiles.user.avatarPath], reason: 'old one gone');

    final kept = profiles.user.avatarPath;
    profiles.saveFailure = AppErrorType.database;
    await choose('Choose from gallery');
    expect(profiles.user.avatarPath, kept);
    expect(profiles.files, [kept], reason: 'the new upload is cleaned up');
    profiles.saveFailure = null;

    app.backend.media.photo = Uint8List.fromList('<svg></svg>'.codeUnits);
    await choose('Choose from gallery');
    expect(find.text(AppErrorType.imageInvalid.message), findsOneWidget);

    await choose('Remove photo');
    expect(profiles.user.avatarPath, isNull);
    expect(profiles.files, isEmpty);
    await app.close();
  });

  appTest('settings save, and roll back when saving fails', (tester) async {
    final app = await startApp(tester, at: AppRoutes.settingsPrivacy);
    final settings = app.backend.settings;
    await tester.tap(find.text('Read receipts'));
    await app.settle(300);
    expect(settings.writes, [
      {'read_receipts_enabled': false},
    ]);
    await tester.tap(find.text('Last seen'));
    await app.settle(500);
    await tester.tap(find.text('Nobody'));
    await app.settle(500);
    expect(settings.settings.lastSeen, Audience.nobody);

    settings.failure = AppErrorType.network;
    await tester.tap(find.text('Read receipts'));
    await app.settle(300);
    expect(find.text(AppErrorType.network.message), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    await app.close();
  });

  appTest('the theme follows the account', (tester) async {
    final backend = TestBackend();
    backend.settings.settings = const UserSettingsModel(
      theme: ThemeChoice.dark,
    );
    final app = await startApp(
      tester,
      at: AppRoutes.settings,
      backend: backend,
    );
    expect(app.container.read(themeModeProvider), ThemeMode.dark);
    await tester.scrollUntilVisible(find.text('Dark mode'), 200);
    await tester.tap(find.text('Dark mode'));
    await app.settle(500);
    expect(app.container.read(themeModeProvider), ThemeMode.light);
    expect(backend.settings.settings.theme, ThemeChoice.light);
    await app.close();
  });

  appTest('deletion can be requested and cancelled', (tester) async {
    final app = await startApp(tester, at: AppRoutes.settingsDelete);
    await tester.enterText(find.byType(TextField), 'DELETE');
    await tester.pump();
    await tester.ensureVisible(find.text('Request deletion'));
    await tester.tap(find.text('Request deletion'));
    await app.settle(600);
    expect(app.backend.settings.hasRequest, isTrue);
    expect(find.text('Deletion requested'), findsOneWidget);
    await tester.tap(find.text('Keep my account'));
    await app.settle(600);
    expect(app.backend.settings.hasRequest, isFalse);
    await app.close();
  });

  appTest('log out asks first, then ends the session', (tester) async {
    final app = await startApp(tester, at: AppRoutes.settings);
    await tester.scrollUntilVisible(find.text('Delete account'), 300);
    await app.settle(200);
    await tester.tap(find.text('Log out'));
    await app.settle(500);
    await tester.tap(find.text('Cancel'));
    await app.settle(500);
    expect(app.location, AppRoutes.settings);
    await tester.tap(find.text('Log out'));
    await app.settle(500);
    await tester.tap(find.text('Log out').last);
    await app.settle();
    expect(app.location, AppRoutes.login);
    expect(app.backend.presence.touches.last, isFalse);
    expect(app.backend.presence.connection, isNull);
    expect(find.text(AppErrorType.sessionExpired.message), findsNothing);
    expect(app.container.read(profileProvider).value, isNull);
    await app.close();
  });

  appTest('an ended session returns to login and says why', (tester) async {
    final app = await startApp(tester, at: AppRoutes.settingsPrivacy);
    app.backend.auth.emit(null);
    await app.settle();
    expect(app.location, AppRoutes.login);
    expect(find.text(AppErrorType.sessionExpired.message), findsOneWidget);
    await app.close();
  });

  group('Presence', () {
    appTest('a lost connection is offline at once', (tester) async {
      final app = await startApp(tester, at: AppRoutes.chats);
      final presence = app.backend.presence;
      bool isOnline() => app.container.read(currentUserProvider).isOnline;
      expect(isOnline(), isTrue);
      expect(presence.touches, [true]);

      presence.connection!.add(ConnectionStatus.offline);
      await tester.pump();
      expect(isOnline(), isFalse);
      expect(find.text('Reconnecting…'), findsNothing);
      await app.settle(ConnectionBanner.patience.inMilliseconds + 400);
      expect(find.text('Reconnecting…'), findsOneWidget);

      presence.connection!.add(ConnectionStatus.online);
      await app.settle(500);
      expect(isOnline(), isTrue);
      expect(find.text('Reconnecting…'), findsNothing);
      await app.close();
    });

    appTest('hiding the app goes offline, showing it comes back', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.chats);
      final presence = app.backend.presence;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(app.container.read(presenceProvider), ConnectionStatus.offline);
      expect(presence.touches, [true, false]);
      expect(presence.connection, isNull);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.settle(300);
      expect(app.container.read(presenceProvider), ConnectionStatus.online);
      expect(presence.announcements, 2);
      await app.close();
    });

    appTest('last seen is written every five minutes, not more', (
      tester,
    ) async {
      final app = await startApp(tester, at: AppRoutes.chats);
      final before = app.backend.presence.touches.length;
      await tester.pump(const Duration(minutes: 4));
      expect(app.backend.presence.touches, hasLength(before));
      await tester.pump(const Duration(minutes: 2));
      expect(app.backend.presence.touches, hasLength(before + 1));
      await app.close();
    });
  });
}
