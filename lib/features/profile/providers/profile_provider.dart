import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/user_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/profile_repository.dart';

/// The signed-in person's profile, or null when nobody is signed in.
final profileProvider = AsyncNotifierProvider<ProfileController, UserModel?>(
  ProfileController.new,
  // Failures get a Try again button instead of silent repeats.
  retry: (_, _) => null,
);

class ProfileController extends AsyncNotifier<UserModel?> {
  ProfileRepository get _profiles => ref.read(profileRepositoryProvider);

  @override
  Future<UserModel?> build() async {
    final userId = ref.watch(userIdProvider);
    if (userId == null) return null;
    return ref.watch(profileRepositoryProvider).fetch(userId);
  }

  String get _userId {
    final id = ref.read(userIdProvider);
    if (id == null) throw const AppException(AppErrorType.sessionExpired);
    return id;
  }

  /// Drops answers that arrive after someone signed out or switched account.
  void _store(UserModel user) {
    if (ref.mounted && ref.read(userIdProvider) == user.id) {
      state = AsyncData(user);
    }
  }

  Future<void> refresh() async => _store(await _profiles.fetch(_userId));

  Future<void> complete({
    required String name,
    required String username,
    required String bio,
    required String? avatarPath,
  }) async => _store(
    await _profiles.complete(
      name: name,
      username: username,
      bio: bio,
      avatarPath: avatarPath,
    ),
  );

  /// The username goes first: it is the part that can be refused, and then
  /// nothing else has changed.
  Future<void> save({
    required String name,
    required String username,
    required String bio,
  }) async {
    final current = state.value;
    if (username != current?.username) {
      _store(await _profiles.changeUsername(username));
    }
    if (name != current?.name || bio != current?.about) {
      _store(await _profiles.updateDetails(_userId, name: name, bio: bio));
    }
  }

  /// Uploads, switches the profile over, then deletes the old file. If saving
  /// fails, the new file is removed and the old picture stays.
  Future<void> replacePhoto(Uint8List bytes) async {
    final userId = _userId;
    final old = state.value?.avatarPath;
    final path = await _profiles.uploadAvatar(userId, bytes);
    try {
      _store(await _profiles.setAvatar(userId, path));
    } on AppException {
      await _discard(path);
      rethrow;
    }
    await _discard(old);
  }

  Future<void> removePhoto() async {
    final old = state.value?.avatarPath;
    if (old == null) return;
    _store(await _profiles.setAvatar(_userId, null));
    await _discard(old);
  }

  /// A leftover file is harmless, so failing to delete it is not an error.
  Future<void> _discard(String? path) async {
    if (path == null) return;
    try {
      await _profiles.deleteAvatar(path);
    } on AppException catch (error) {
      debugPrint('Old picture not deleted: ${error.type.name}');
    }
  }
}

/// What someone typed on the first setup screen, kept until the second saves.
@immutable
class ProfileDraft {
  const ProfileDraft({
    required this.name,
    required this.bio,
    required this.avatarPath,
  });

  final String name;
  final String bio;
  final String? avatarPath;
}

final profileDraftProvider =
    NotifierProvider<ProfileDraftController, ProfileDraft?>(
      ProfileDraftController.new,
    );

class ProfileDraftController extends Notifier<ProfileDraft?> {
  @override
  ProfileDraft? build() {
    ref.watch(userIdProvider);
    return null;
  }

  /// Uploads [photo] if there is a new one, and remembers the rest.
  Future<void> save({
    required String name,
    required String bio,
    Uint8List? photo,
  }) async {
    final userId = ref.read(userIdProvider);
    if (userId == null) throw const AppException(AppErrorType.sessionExpired);
    final profiles = ref.read(profileRepositoryProvider);
    final previous = state?.avatarPath;
    var path = previous ?? ref.read(profileProvider).value?.avatarPath;
    if (photo != null) {
      path = await profiles.uploadAvatar(userId, photo);
      if (previous != null) {
        unawaited(profiles.deleteAvatar(previous).catchError((Object _) {}));
      }
    }
    if (!ref.mounted) return;
    state = ProfileDraft(name: name, bio: bio, avatarPath: path);
  }
}
