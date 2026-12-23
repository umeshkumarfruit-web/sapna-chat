import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/authentication/screens/login_screen.dart';
import '../../features/authentication/screens/otp_screen.dart';
import '../../features/authentication/screens/profile_setup_screen.dart';
import '../../features/authentication/screens/profile_unavailable_screen.dart';
import '../../features/authentication/screens/setup_required_screen.dart';
import '../../features/authentication/screens/signup_screen.dart';
import '../../features/authentication/screens/username_screen.dart';
import '../../features/blocked_users/screens/blocked_contacts_screen.dart';
import '../../features/calls/screens/call_screen.dart';
import '../../features/calls/screens/calls_screen.dart';
import '../../features/chats/screens/archived_chats_screen.dart';
import '../../features/chats/screens/chats_home_screen.dart';
import '../../features/chats/screens/chats_layout.dart';
import '../../features/chats/screens/conversation_screen.dart';
import '../../features/contacts/screens/contacts_screen.dart';
import '../../features/contacts/screens/user_profile_screen.dart';
import '../../features/home/screens/home_shell.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/profile/screens/edit_profile_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/settings/screens/about_screen.dart';
import '../../features/settings/screens/account_screen.dart';
import '../../features/settings/screens/appearance_screen.dart';
import '../../features/settings/screens/archive_settings_screen.dart';
import '../../features/settings/screens/chat_history_screen.dart';
import '../../features/settings/screens/delete_account_screen.dart';
import '../../features/settings/screens/help_screen.dart';
import '../../features/settings/screens/notifications_screen.dart';
import '../../features/settings/screens/privacy_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/settings/screens/wallpaper_screen.dart';
import '../../features/splash/screens/splash_screen.dart';
import '../../features/stories/screens/photo_story_screen.dart';
import '../../features/stories/screens/story_create_screen.dart';
import '../../features/stories/screens/story_viewer_screen.dart';
import '../../features/stories/screens/text_story_screen.dart';
import '../../features/stories/screens/updates_screen.dart';
import '../../features/user_search/screens/find_people_screen.dart';
import '../../models/call_model.dart';
import '../../shared/widgets/state_views.dart';
import '../extensions/context_extensions.dart';
import 'app_routes.dart';
import 'page_transitions.dart';
import 'router_gate.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final gate = RouterGate(ref);
  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: gate,
    redirect: (_, state) => gate.redirect(state.uri),
    routes: buildRoutes(),
    errorBuilder: (_, _) => const _NotFoundScreen(),
  );
  ref
    ..onDispose(router.dispose)
    ..onDispose(gate.dispose);
  return router;
});

List<RouteBase> buildRoutes() {
  final chatsKey = GlobalKey<NavigatorState>(debugLabel: 'chats');
  GoRoute page(String path, Widget screen) =>
      GoRoute(path: path, builder: (_, _) => screen);

  return [
    GoRoute(path: '/', redirect: (_, _) => AppRoutes.splash),
    page(AppRoutes.splash, const SplashScreen()),
    GoRoute(
      path: AppRoutes.onboarding,
      pageBuilder: (_, state) => fadePage(state, const OnboardingScreen()),
    ),
    GoRoute(
      path: AppRoutes.login,
      pageBuilder: (_, state) => fadePage(state, const LoginScreen()),
    ),
    page(AppRoutes.signup, const SignupScreen()),
    page(AppRoutes.otp, const OtpScreen()),
    page(AppRoutes.profileSetup, const ProfileSetupScreen()),
    page(AppRoutes.usernameSetup, const UsernameScreen()),
    page(AppRoutes.setupRequired, const SetupRequiredScreen()),
    page(AppRoutes.profileUnavailable, const ProfileUnavailableScreen()),
    StatefulShellRoute.indexedStack(
      builder: (_, state, shell) => HomeShell(
        shell: shell,
        hasOpenChat:
            shell.currentIndex == 0 && state.uri.pathSegments.length > 1,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            ShellRoute(
              navigatorKey: chatsKey,
              builder: (_, state, child) => ChatsLayout(
                selectedChatId: state.uri.pathSegments.elementAtOrNull(1),
                child: child,
              ),
              routes: [
                GoRoute(
                  path: AppRoutes.chats,
                  builder: (_, _) => const ChatsHomeScreen(),
                  routes: [
                    GoRoute(
                      path: ':chatId',
                      pageBuilder: (context, state) {
                        final id = state.pathParameters['chatId']!;
                        final screen = ConversationScreen(
                          key: ValueKey(id),
                          chatId: id,
                          jumpTo: int.tryParse(
                            state.uri.queryParameters['message'] ?? '',
                          ),
                        );
                        return context.isCompact
                            ? MaterialPage(key: state.pageKey, child: screen)
                            : NoTransitionPage(
                                key: state.pageKey,
                                child: screen,
                              );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [page(AppRoutes.updates, const UpdatesScreen())],
        ),
        StatefulShellBranch(
          routes: [page(AppRoutes.calls, const CallsScreen())],
        ),
        StatefulShellBranch(
          routes: [page(AppRoutes.contacts, const ContactsScreen())],
        ),
      ],
    ),
    page(AppRoutes.archived, const ArchivedChatsScreen()),
    page(AppRoutes.findPeople, const FindPeopleScreen()),
    GoRoute(
      path: '/user/:userId',
      builder: (_, state) =>
          UserProfileScreen(userId: state.pathParameters['userId']!),
    ),
    GoRoute(
      path: '/stories/:userId',
      pageBuilder: (_, state) => immersivePage(
        state,
        StoryViewerScreen(
          key: ValueKey(state.uri),
          userId: state.pathParameters['userId']!,
        ),
      ),
    ),
    page(AppRoutes.storyCreate, const StoryCreateScreen()),
    page(AppRoutes.storyText, const TextStoryScreen()),
    GoRoute(
      path: AppRoutes.storyPhoto,
      // The photo lives in memory, so a page refresh returns to the picker.
      redirect: (_, state) =>
          state.extra is Uint8List ? null : AppRoutes.storyCreate,
      builder: (_, state) => PhotoStoryScreen(bytes: state.extra! as Uint8List),
    ),
    GoRoute(
      path: '/call/:userId',
      pageBuilder: (_, state) => immersivePage(
        state,
        CallScreen(
          key: ValueKey(state.uri),
          userId: state.pathParameters['userId']!,
          type: state.uri.queryParameters['type'] == CallType.video.name
              ? CallType.video
              : CallType.audio,
          isIncoming: state.uri.queryParameters['incoming'] == 'true',
        ),
      ),
    ),
    page(AppRoutes.profile, const ProfileScreen()),
    page(AppRoutes.profileEdit, const EditProfileScreen()),
    page(AppRoutes.settings, const SettingsScreen()),
    page(AppRoutes.settingsAccount, const AccountScreen()),
    page(AppRoutes.settingsPrivacy, const PrivacyScreen()),
    page(AppRoutes.settingsBlocked, const BlockedContactsScreen()),
    page(AppRoutes.settingsWallpaper, const WallpaperScreen()),
    page(AppRoutes.settingsHistory, const ChatHistoryScreen()),
    page(AppRoutes.settingsArchive, const ArchiveSettingsScreen()),
    page(AppRoutes.settingsNotifications, const NotificationsScreen()),
    page(AppRoutes.settingsAppearance, const AppearanceScreen()),
    page(AppRoutes.settingsHelp, const HelpScreen()),
    page(AppRoutes.settingsAbout, const AboutScreen()),
    page(AppRoutes.settingsDelete, const DeleteAccountScreen()),
  ];
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: EmptyState(
      title: 'Page not found',
      message: 'This link does not lead anywhere in Sapna Chat.',
      action: FilledButton(
        onPressed: () => context.go(AppRoutes.chats),
        child: const Text('Go to chats'),
      ),
    ),
  );
}
