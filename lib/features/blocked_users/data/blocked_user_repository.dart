import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/contact_model.dart';
import '../../../services/supabase_service.dart';
import '../../contacts/data/contact_rows.dart';

abstract interface class BlockedUserRepository {
  /// People the signed-in person blocked, sorted by name.
  Future<List<ContactModel>> fetchAll();

  /// Also ends the friendship and closes any open request.
  Future<void> block(String userId);
  Future<void> unblock(String userId);
}

final blockedUserRepositoryProvider = Provider<BlockedUserRepository>(
  (ref) => SupabaseBlockedUserRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseBlockedUserRepository implements BlockedUserRepository {
  const SupabaseBlockedUserRepository(this._client);

  static const int _pageSize = 500;

  final SupabaseClient _client;

  @override
  Future<List<ContactModel>> fetchAll() => guardRequest(() async {
    final blocked = <ContactModel>[];
    while (true) {
      final rows = await _client
          .rpc<List<dynamic>>('get_blocked_users')
          .order('id', ascending: true)
          .range(blocked.length, blocked.length + _pageSize - 1);
      blocked.addAll(
        contactsFromRows(_client, rows, status: ContactStatus.blocked),
      );
      if (rows.length < _pageSize) break;
    }
    return blocked..sort(byName);
  });

  @override
  Future<void> block(String userId) => guardRequest(
    () => _client.rpc<void>('block_user', params: {'target': userId}),
  );

  @override
  Future<void> unblock(String userId) => guardRequest(
    () => _client.rpc<void>('unblock_user', params: {'target': userId}),
  );
}
