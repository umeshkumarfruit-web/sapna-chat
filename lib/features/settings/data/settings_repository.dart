import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/user_settings_model.dart';
import '../../../services/supabase_service.dart';

abstract interface class SettingsRepository {
  Future<UserSettingsModel> fetch(String userId);

  /// Writes only the given [changes], so two devices do not undo each other.
  Future<UserSettingsModel> update(String userId, Map<String, Object> changes);

  Future<bool> hasDeletionRequest(String userId);
  Future<void> requestDeletion(String userId);
  Future<void> cancelDeletion();
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SupabaseSettingsRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseSettingsRepository implements SettingsRepository {
  const SupabaseSettingsRepository(this._client);

  static const String _columns =
      'theme, notification_enabled, last_seen_visibility, '
      'profile_photo_visibility, read_receipts_enabled, phone_discoverable, '
      'keep_archived, notification_preview';

  final SupabaseClient _client;

  @override
  Future<UserSettingsModel> fetch(String userId) => guardRequest(() async {
    final rows = await _client
        .from('user_settings')
        .select(_columns)
        .eq('user_id', userId);
    if (rows.isEmpty) throw const AppException(AppErrorType.database);
    return UserSettingsModel.fromRow(rows.single);
  });

  @override
  Future<UserSettingsModel> update(
    String userId,
    Map<String, Object> changes,
  ) => guardRequest(() async {
    final rows = await _client
        .from('user_settings')
        .update(changes)
        .eq('user_id', userId)
        .select(_columns);
    if (rows.isEmpty) throw const AppException(AppErrorType.unauthorized);
    return UserSettingsModel.fromRow(rows.single);
  });

  @override
  Future<bool> hasDeletionRequest(String userId) => guardRequest(() async {
    final rows = await _client
        .from('account_deletion_requests')
        .select('id')
        .eq('user_id', userId)
        .inFilter('status', ['pending', 'processing'])
        .limit(1);
    return rows.isNotEmpty;
  });

  @override
  Future<void> requestDeletion(String userId) => guardRequest(
    () => _client.from('account_deletion_requests').insert({'user_id': userId}),
  );

  @override
  Future<void> cancelDeletion() =>
      guardRequest(() => _client.rpc<void>('cancel_account_deletion'));
}
