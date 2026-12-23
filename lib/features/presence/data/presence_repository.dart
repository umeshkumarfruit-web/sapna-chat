import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/user_presence_model.dart';
import '../../../services/supabase_service.dart';

abstract interface class PresenceRepository {
  /// Announces [userId] as online for as long as the stream has a listener.
  Stream<ConnectionStatus> announce(String userId);

  /// Whether [userId] is online now. Emits false the moment this device can no
  /// longer tell, so a lost connection never leaves someone looking online.
  Stream<bool> watch(String userId);

  /// Stores the last-seen time. The server decides what time it is.
  Future<void> touch({required bool online});

  /// Last-seen times that the caller is allowed to see.
  Future<Map<String, DateTime>> lastSeen(List<String> userIds);
}

final presenceRepositoryProvider = Provider<PresenceRepository>(
  (ref) => SupabasePresenceRepository(ref.watch(supabaseClientProvider)),
);

class SupabasePresenceRepository implements PresenceRepository {
  const SupabasePresenceRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel _channel(String userId) => _client.channel(
    'presence:$userId',
    opts: RealtimeChannelConfig(private: true, key: userId, enabled: true),
  );

  @override
  Stream<ConnectionStatus> announce(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<ConnectionStatus> controller;
    void emit(ConnectionStatus status) {
      if (!controller.isClosed) controller.add(status);
    }

    Future<void> onSubscribed() async {
      final answer = await channel.track({'online': true});
      emit(
        answer == ChannelResponse.ok
            ? ConnectionStatus.online
            : ConnectionStatus.connecting,
      );
    }

    controller = StreamController<ConnectionStatus>(
      onListen: () {
        emit(ConnectionStatus.connecting);
        channel = _channel(userId)
          ..subscribe((status, _) {
            if (status == RealtimeSubscribeStatus.subscribed) {
              unawaited(onSubscribed());
            } else {
              emit(ConnectionStatus.offline);
            }
          });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }

  @override
  Stream<bool> watch(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<bool> controller;
    void emit({required bool online}) {
      if (!controller.isClosed) controller.add(online);
    }

    controller = StreamController<bool>(
      onListen: () {
        emit(online: false);
        channel = _channel(userId);
        channel
            .onPresenceSync(
              (_) => emit(online: channel.presenceState().isNotEmpty),
            )
            .subscribe((status, _) {
              if (status != RealtimeSubscribeStatus.subscribed) {
                emit(online: false);
              }
            });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream.distinct();
  }

  @override
  Future<void> touch({required bool online}) => guardRequest(
    () => _client.rpc<void>('touch_presence', params: {'online': online}),
    timeout: const Duration(seconds: 5),
  );

  @override
  Future<Map<String, DateTime>> lastSeen(List<String> userIds) =>
      guardRequest(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_last_seen',
          params: {'user_ids': userIds},
        );
        return {
          for (final row in rows.cast<Map<String, dynamic>>())
            if (row['last_seen_at'] case final String time)
              row['user_id'] as String: DateTime.parse(time).toLocal(),
        };
      });
}
