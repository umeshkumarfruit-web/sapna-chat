import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/user_settings_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/settings_repository.dart';

/// Settings saved with the account.
final userSettingsProvider =
    AsyncNotifierProvider<UserSettingsController, UserSettingsModel>(
      UserSettingsController.new,
      retry: (_, _) => null,
    );

class UserSettingsController extends AsyncNotifier<UserSettingsModel> {
  @override
  Future<UserSettingsModel> build() async {
    final userId = ref.watch(userIdProvider);
    if (userId == null) return const UserSettingsModel();
    return ref.watch(settingsRepositoryProvider).fetch(userId);
  }

  /// Shows the change at once, and takes it back if saving fails.
  Future<void> change(
    UserSettingsModel Function(UserSettingsModel settings) apply,
  ) async {
    final userId = ref.read(userIdProvider);
    if (userId == null) throw const AppException(AppErrorType.sessionExpired);
    final before = state.value;
    // Never save guesses over settings that have not loaded.
    if (before == null) throw const AppException(AppErrorType.network);
    final after = apply(before);
    final old = before.toRow();
    final changes = {
      for (final MapEntry(:key, :value) in after.toRow().entries)
        if (old[key] != value) key: value,
    };
    if (changes.isEmpty) return;
    state = AsyncData(after);
    try {
      await ref.read(settingsRepositoryProvider).update(userId, changes);
    } on AppException {
      // Undo only this change; another one may have been saved meanwhile.
      if (ref.mounted && ref.read(userIdProvider) == userId) {
        state = AsyncData(
          UserSettingsModel.fromRow({
            ...?state.value?.toRow(),
            for (final key in changes.keys) key: old[key]!,
          }),
        );
      }
      rethrow;
    }
  }
}

/// True while a request to delete the account is open.
final deletionRequestProvider =
    AsyncNotifierProvider<DeletionRequestController, bool>(
      DeletionRequestController.new,
      retry: (_, _) => null,
    );

class DeletionRequestController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final userId = ref.watch(userIdProvider);
    if (userId == null) return false;
    return ref.watch(settingsRepositoryProvider).hasDeletionRequest(userId);
  }

  Future<void> request() async {
    final userId = ref.read(userIdProvider);
    if (userId == null) throw const AppException(AppErrorType.sessionExpired);
    await ref.read(settingsRepositoryProvider).requestDeletion(userId);
    if (ref.mounted) state = const AsyncData(true);
  }

  Future<void> cancel() async {
    await ref.read(settingsRepositoryProvider).cancelDeletion();
    if (ref.mounted) state = const AsyncData(false);
  }
}
