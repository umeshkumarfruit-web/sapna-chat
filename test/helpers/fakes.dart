import 'dart:async';
import 'dart:typed_data';

import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/core/utils/image_rules.dart';
import 'package:sapna_chat/features/authentication/data/auth_repository.dart';
import 'package:sapna_chat/features/presence/data/presence_repository.dart';
import 'package:sapna_chat/features/profile/data/profile_repository.dart';
import 'package:sapna_chat/features/settings/data/settings_repository.dart';
import 'package:sapna_chat/models/user_model.dart';
import 'package:sapna_chat/models/user_presence_model.dart';
import 'package:sapna_chat/models/user_settings_model.dart';

/// Stand-ins for Supabase in widget tests only. The app itself has no fake
/// sign-in. `test/backend` checks the real repositories.
class FakeAuth implements AuthRepository {
  FakeAuth({AuthUser? user, this.known = const {'+915550100001'}})
    : currentUser = user;

  static const AuthUser aarav = AuthUser(id: 'u1', phone: '+915550100001');
  static const String code = '123456';

  final Set<String> known;
  final _changes = StreamController<AuthUser?>.broadcast();
  final List<String> requested = [];
  AppErrorType? failure;

  @override
  AuthUser? currentUser;

  @override
  Stream<AuthUser?> get changes => _changes.stream;

  void emit(AuthUser? user) {
    currentUser = user;
    _changes.add(user);
  }

  @override
  Future<void> signInWithGoogle() async {
    if (failure case final type?) throw AppException(type);
    emit(const AuthUser(id: 'u1', phone: '', email: 'aarav@example.com'));
  }

  @override
  Future<void> requestCode(String phone, {required bool createAccount}) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (failure case final type?) throw AppException(type);
    if (!createAccount && !known.contains(phone)) {
      throw const AppException(AppErrorType.accountNotFound);
    }
    requested.add(phone);
  }

  @override
  Future<AuthUser> verifyCode(String phone, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (code != FakeAuth.code) {
      throw const AppException(AppErrorType.otpInvalid);
    }
    emit(AuthUser(id: 'u1', phone: phone));
    return currentUser!;
  }

  @override
  Future<void> signOut() async => emit(null);
}

class FakeProfiles implements ProfileRepository {
  FakeProfiles({UserModel? user}) : user = user ?? aarav;

  static const UserModel aarav = UserModel(
    id: 'u1',
    name: 'Aarav Sharma',
    username: 'aarav',
    phone: '',
    avatar: '',
    avatarPath: 'u1/old.jpg',
    about: 'Chai first, replies later.',
  );
  static const UserModel unfinished = UserModel(
    id: 'u1',
    name: '',
    username: '',
    phone: '',
    avatar: '',
  );

  UserModel user;
  AppErrorType? fetchFailure;
  AppErrorType? saveFailure;
  final List<String> files = ['u1/old.jpg'];

  UserModel _with({
    String? name,
    String? username,
    String? about,
    String? path,
  }) => user = UserModel(
    id: user.id,
    name: name ?? user.name,
    username: username ?? user.username,
    phone: '',
    avatar: '',
    about: about ?? user.about,
    avatarPath: path ?? user.avatarPath,
  );

  void _guard() {
    if (saveFailure case final type?) throw AppException(type);
  }

  @override
  Future<UserModel> fetch(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (fetchFailure case final type?) throw AppException(type);
    return user;
  }

  @override
  Future<UsernameStatus> checkUsername(String username) async =>
      switch (username.toLowerCase()) {
        'kabir' => UsernameStatus.taken,
        'admin' => UsernameStatus.reserved,
        _ => UsernameStatus.available,
      };

  @override
  Future<UserModel> complete({
    required String name,
    required String username,
    required String bio,
    required String? avatarPath,
  }) async {
    _guard();
    return _with(name: name, username: username, about: bio, path: avatarPath);
  }

  @override
  Future<UserModel> updateDetails(
    String userId, {
    required String name,
    required String bio,
  }) async {
    _guard();
    return _with(name: name, about: bio);
  }

  @override
  Future<UserModel> changeUsername(String username) async {
    _guard();
    return _with(username: username);
  }

  @override
  Future<UserModel> setAvatar(String userId, String? path) async {
    _guard();
    return user = UserModel(
      id: user.id,
      name: user.name,
      username: user.username,
      phone: '',
      avatar: '',
      about: user.about,
      avatarPath: path,
    );
  }

  @override
  Future<String> uploadAvatar(String userId, Uint8List bytes) async {
    ImageRules.requireAvatar(bytes);
    final path = '$userId/new${files.length}.png';
    files.add(path);
    return path;
  }

  @override
  Future<void> deleteAvatar(String path) async => files.remove(path);
}

class FakeSettings implements SettingsRepository {
  UserSettingsModel settings = const UserSettingsModel();
  AppErrorType? failure;
  bool hasRequest = false;
  final List<Map<String, Object>> writes = [];

  @override
  Future<UserSettingsModel> fetch(String userId) async => settings;

  @override
  Future<UserSettingsModel> update(
    String userId,
    Map<String, Object> changes,
  ) async {
    if (failure case final type?) throw AppException(type);
    writes.add(changes);
    return settings = UserSettingsModel.fromRow({
      ...settings.toRow(),
      ...changes,
    });
  }

  @override
  Future<bool> hasDeletionRequest(String userId) async => hasRequest;

  @override
  Future<void> requestDeletion(String userId) async => hasRequest = true;

  @override
  Future<void> cancelDeletion() async => hasRequest = false;
}

class FakePresence implements PresenceRepository {
  final List<bool> touches = [];
  final Map<String, StreamController<bool>> watched = {};
  StreamController<ConnectionStatus>? connection;
  int announcements = 0;

  @override
  Stream<ConnectionStatus> announce(String userId) {
    announcements++;
    final controller = StreamController<ConnectionStatus>(sync: true);
    controller.onListen = () => controller.add(ConnectionStatus.online);
    // An async callback completes inside the test's fake clock.
    controller.onCancel = () async => connection = null;
    connection = controller;
    return controller.stream;
  }

  @override
  Stream<bool> watch(String userId) =>
      (watched[userId] ??= StreamController<bool>()).stream;

  @override
  Future<void> touch({required bool online}) async => touches.add(online);

  @override
  Future<Map<String, DateTime>> lastSeen(List<String> userIds) async => {
    for (final id in userIds) id: DateTime(2026, 1, 1, 9, 30),
  };
}
