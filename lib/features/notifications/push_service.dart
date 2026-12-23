import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_exceptions.dart';
import '../../services/supabase_service.dart';

/// Where push messages come from. The app has no Firebase project yet, so the
/// only version says that push is not available. NOTIFICATIONS_SETUP.md lists
/// what a Firebase version needs.
abstract interface class PushService {
  /// The address of this device, or null without push or without permission.
  Future<String?> token();

  /// The id of the conversation whose notification was tapped.
  Stream<String> get opened;
}

class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get opened => const Stream.empty();
}

final pushServiceProvider = Provider<PushService>(
  (ref) => const NoPushService(),
);

/// Stores device addresses for the server that sends notifications.
class PushTokenRepository {
  const PushTokenRepository(this._client);

  final SupabaseClient _client;

  Future<void> register(String token, String platform) => guardRequest(
    () => _client.rpc<void>(
      'register_push_token',
      params: {'token': token, 'platform': platform},
    ),
  );

  Future<void> remove(String token) => guardRequest(
    () => _client.rpc<void>('remove_push_token', params: {'token': token}),
  );
}

final pushTokenRepositoryProvider = Provider<PushTokenRepository>(
  (ref) => PushTokenRepository(ref.watch(supabaseClientProvider)),
);
