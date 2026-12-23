import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../services/supabase_service.dart';

/// The server decides who may do what, and refuses with a clear reason.
abstract interface class FriendRequestRepository {
  /// Returns the id of the new request.
  Future<String> send(String userId);

  /// Only the receiver can accept or reject, only the sender can cancel.
  Future<void> accept(String requestId);
  Future<void> reject(String requestId);
  Future<void> cancel(String requestId);
}

final friendRequestRepositoryProvider = Provider<FriendRequestRepository>(
  (ref) => SupabaseFriendRequestRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseFriendRequestRepository implements FriendRequestRepository {
  const SupabaseFriendRequestRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<String> send(String userId) => guardRequest(
    () =>
        _client.rpc<String>('send_friend_request', params: {'target': userId}),
  );

  Future<void> _close(String function, String requestId) => guardRequest(
    () => _client.rpc<void>(function, params: {'request_id': requestId}),
  );

  @override
  Future<void> accept(String requestId) =>
      _close('accept_friend_request', requestId);

  @override
  Future<void> reject(String requestId) =>
      _close('reject_friend_request', requestId);

  @override
  Future<void> cancel(String requestId) =>
      _close('cancel_friend_request', requestId);
}
