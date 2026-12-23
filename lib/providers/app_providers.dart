import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';
import '../services/media_service.dart';
import '../services/mock/mock_repositories.dart';
import '../services/mock/sample_users.dart';
import '../services/repositories/repositories.dart';

// Repositories. Swap these bindings for Supabase versions in a later phase.
final userRepositoryProvider = Provider<UserRepository>(
  (ref) => const MockUserRepository(),
);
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

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void set(ThemeMode mode) => state = mode;
}

/// The signed-in person. Edits stay in memory until a backend exists.
final currentUserProvider = NotifierProvider<CurrentUserController, UserModel>(
  CurrentUserController.new,
);

class CurrentUserController extends Notifier<UserModel> {
  @override
  UserModel build() => SampleUsers.me;

  void update(UserModel user) => state = user;
}

/// Everyone the app can show, keyed by id and including the current user.
final usersProvider = Provider<Map<String, UserModel>>((ref) {
  final me = ref.watch(currentUserProvider);
  final others = ref.watch(_otherUsersProvider);
  return {me.id: me, ...others};
});

final _otherUsersProvider = Provider<Map<String, UserModel>>(
  (ref) => {for (final user in SampleUsers.others()) user.id: user},
);
