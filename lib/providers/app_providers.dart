import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/errors/app_exceptions.dart';
import '../features/authentication/providers/auth_provider.dart';
import '../features/presence/providers/presence_provider.dart';
import '../features/profile/providers/profile_provider.dart';
import '../features/settings/providers/user_settings_provider.dart';
import '../models/user_model.dart';
import '../models/user_presence_model.dart';
import '../models/user_settings_model.dart';
import '../services/media_service.dart';
import '../services/mock/mock_repositories.dart';
import '../services/mock/sample_users.dart';
import '../services/repositories/repositories.dart';

// Sample data for features that later phases connect: chats, stories, calls
// and contacts. The account, profile and settings are real; their repositories
// live in each feature's `data` folder.
final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => const MockChatRepository(),
);
final storyRepositoryProvider = Provider<StoryRepository>(
  (ref) => const MockStoryRepository(),
);
final callRepositoryProvider = Provider<CallRepository>(
  (ref) => const MockCallRepository(),
);
final contactRepositoryProvider = Provider<ContactRepository>(
  (ref) => const MockContactRepository(),
);
final mediaServiceProvider = Provider<MediaService>((ref) => MediaService());

// App-wide state.
final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// Follows the account's saved theme, and saves changes back to it.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    ref.listen(userSettingsProvider, (_, next) {
      final saved = next.value;
      if (saved != null && ref.read(authProvider).isSignedIn) {
        state = ThemeMode.values.byName(saved.theme.name);
      }
    });
    return ThemeMode.light;
  }

  void set(ThemeMode mode) {
    state = mode;
    if (ref.read(authProvider).isSignedIn) unawaited(_save(mode));
  }

  Future<void> _save(ThemeMode mode) async {
    try {
      await ref
          .read(userSettingsProvider.notifier)
          .change((s) => s.copyWith(theme: ThemeChoice.parse(mode.name)));
    } on AppException catch (error) {
      // The look still changes here. Only syncing it failed.
      debugPrint('Theme not saved: ${error.type.name}');
    }
  }
}

/// The signed-in person as the UI shows them.
final currentUserProvider = Provider<UserModel>((ref) {
  final profile = ref.watch(profileProvider).value;
  final phone = ref.watch(authProvider.select((s) => s.user?.phone));
  final isOnline = ref.watch(
    presenceProvider.select((s) => s == ConnectionStatus.online),
  );
  return (profile ?? UserModel.empty).copyWith(
    phone: phone,
    isOnline: isOnline,
  );
});

/// Everyone the sample screens can show. Sample data calls the signed-in
/// person [SampleUsers.meId], whatever their real id is.
final usersProvider = Provider<Map<String, UserModel>>((ref) {
  final me = ref.watch(currentUserProvider);
  final others = ref.watch(_otherUsersProvider);
  return {SampleUsers.meId: me, ...others};
});

final _otherUsersProvider = Provider<Map<String, UserModel>>(
  (ref) => {for (final user in SampleUsers.others()) user.id: user},
);
