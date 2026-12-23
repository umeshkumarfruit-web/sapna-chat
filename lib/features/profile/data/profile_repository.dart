import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/utils/image_rules.dart';
import '../../../models/user_model.dart';
import '../../../services/supabase_service.dart';

enum UsernameStatus { available, taken, reserved, invalid }

/// Reads and writes the signed-in person's own profile.
abstract interface class ProfileRepository {
  Future<UserModel> fetch(String userId);

  Future<UsernameStatus> checkUsername(String username);

  /// Saves the whole setup in one database transaction.
  Future<UserModel> complete({
    required String name,
    required String username,
    required String bio,
    required String? avatarPath,
  });

  Future<UserModel> updateDetails(
    String userId, {
    required String name,
    required String bio,
  });

  Future<UserModel> changeUsername(String username);

  /// Points the profile at [path], or at no picture when it is null.
  Future<UserModel> setAvatar(String userId, String? path);

  /// Uploads under a new unique name and returns the path.
  Future<String> uploadAvatar(String userId, Uint8List bytes);

  Future<void> deleteAvatar(String path);
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseProfileRepository implements ProfileRepository {
  const SupabaseProfileRepository(this._client);

  // Rows are read as lists: `maybeSingle()` in postgrest 2.9 replaces the
  // server's error code with a plain HTTP status.
  static const String _columns = 'id, display_name, username, avatar_path, bio';

  final SupabaseClient _client;

  StorageFileApi get _avatars =>
      _client.storage.from(SupabaseConfig.avatarsBucket);

  UserModel _user(Map<String, dynamic> row) {
    final path = row['avatar_path'] as String?;
    return UserModel(
      id: row['id'] as String,
      name: row['display_name'] as String? ?? '',
      username: row['username'] as String? ?? '',
      phone: '',
      about: row['bio'] as String? ?? '',
      avatarPath: path,
      avatar: path == null ? '' : _avatars.getPublicUrl(path),
    );
  }

  @override
  Future<UserModel> fetch(String userId) => guardRequest(() async {
    final rows = await _client
        .from('profiles')
        .select(_columns)
        .eq('id', userId);
    if (rows.isEmpty) throw const AppException(AppErrorType.sessionExpired);
    return _user(rows.single);
  });

  @override
  Future<UsernameStatus> checkUsername(String username) =>
      guardRequest(() async {
        final answer = await _client.rpc<String>(
          'check_username_availability',
          params: {'candidate': username},
        );
        return UsernameStatus.values.asNameMap()[answer] ??
            UsernameStatus.invalid;
      });

  @override
  Future<UserModel> complete({
    required String name,
    required String username,
    required String bio,
    required String? avatarPath,
  }) => guardRequest(() async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'complete_profile',
      params: {
        'p_display_name': name,
        'p_username': username,
        'p_bio': bio,
        'p_avatar_path': avatarPath,
      },
    );
    return _user(row);
  });

  Future<UserModel> _update(String userId, Map<String, Object?> values) =>
      guardRequest(() async {
        final rows = await _client
            .from('profiles')
            .update(values)
            .eq('id', userId)
            .select(_columns);
        if (rows.isEmpty) throw const AppException(AppErrorType.unauthorized);
        return _user(rows.single);
      });

  @override
  Future<UserModel> updateDetails(
    String userId, {
    required String name,
    required String bio,
  }) => _update(userId, {'display_name': name, 'bio': bio});

  @override
  Future<UserModel> changeUsername(String username) => guardRequest(() async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'change_username',
      params: {'new_username': username},
    );
    return _user(row);
  });

  @override
  Future<UserModel> setAvatar(String userId, String? path) =>
      _update(userId, {'avatar_path': path});

  @override
  Future<String> uploadAvatar(String userId, Uint8List bytes) {
    final kind = ImageRules.requireAvatar(bytes);
    final random = Random.secure();
    final unique = [
      DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      for (var i = 0; i < 3; i++) random.nextInt(1 << 30).toRadixString(36),
    ].join('_');
    final path = '$userId/$unique.${kind.extension}';
    return guardRequest(timeout: const Duration(seconds: 60), () async {
      await _avatars.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          contentType: kind.mimeType,
          // The name is unique, so the file never changes.
          cacheControl: '31536000',
        ),
      );
      return path;
    });
  }

  @override
  Future<void> deleteAvatar(String path) =>
      guardRequest(() => _avatars.remove([path]));
}
