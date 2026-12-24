import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/call_model.dart';
import '../../../services/supabase_service.dart';
import '../../chats/data/chat_repository.dart';

/// Places and ends calls, and lists earlier ones. Sound and picture are the
/// job of `CallPeer`.
abstract interface class CallRepository {
  static const int pageSize = 50;

  Future<List<CallModel>> fetchAll({DateTime? before});
  Future<CallModel?> fetch(String callId);

  /// The call that rings for the signed-in person right now.
  Future<CallModel?> ringing();

  /// Rings a friend. The status is `busy` when they are in another call.
  Future<CallModel> start(String callId, String userId, CallType type);
  Future<CallModel> accept(String callId);

  /// Rings a friend to join the running call.
  Future<CallModel> invite(String callId, String userId);

  /// Hangs up, declines or gives up, whichever fits.
  Future<CallModel> end(String callId);
  Future<CallModel> keepAlive(String callId);
  Future<void> clear();

  /// Relay servers for this call, with passwords that expire. Never fails: the
  /// list is empty when there are none, and only a direct connection can work.
  Future<List<Map<String, dynamic>>> relays(String callId);

  /// The id of a call that changed. Null after every (re)connect, because
  /// anything may have changed in between.
  Stream<String?> changes(String userId);

  CallLink link(String callId);
}

typedef CallSignal = Map<String, dynamic>;

/// The private channel on which the devices arrange their connections.
abstract interface class CallLink {
  Stream<CallSignal> get signals;

  /// False when the channel is not open. The signal is then lost. Apps before
  /// 5.3 know calls of two only, so [isGroup] keeps other signals from them.
  bool send(CallSignal signal, {bool isGroup = false});
  Future<void> close();
}

final callRepositoryProvider = Provider<CallRepository>(
  (ref) => SupabaseCallRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseCallRepository implements CallRepository {
  const SupabaseCallRepository(this._client);

  final SupabaseClient _client;

  CallModel _read(Map<String, dynamic> json) => CallModel.fromJson(
    json,
    readPeer(
      _client,
      json['peer_id'] as String,
      json['peer'] as Map<String, dynamic>?,
    ),
    members: [
      for (final item in json['members'] as List<dynamic>)
        if (item case final Map<String, dynamic> member)
          CallMember.fromJson(
            member,
            readPeer(
              _client,
              member['id'] as String,
              member['peer'] as Map<String, dynamic>?,
            ),
          ),
    ],
  );

  Future<CallModel?> _maybe(String name, [Map<String, Object?>? params]) =>
      guardRequest(() async {
        final row = await _client.rpc<Map<String, dynamic>?>(
          name,
          params: params,
        );
        return row == null ? null : _read(row);
      });

  Future<CallModel> _one(String name, Map<String, Object?> params) async {
    final call = await _maybe(name, params);
    return call ?? (throw const AppException(AppErrorType.callUnavailable));
  }

  @override
  Future<List<CallModel>> fetchAll({DateTime? before}) =>
      guardRequest(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_calls',
          params: {
            'before_time': before?.toUtc().toIso8601String(),
            'page_size': CallRepository.pageSize,
          },
        );
        return [for (final row in rows) _read(row as Map<String, dynamic>)];
      });

  @override
  Future<CallModel?> fetch(String callId) =>
      _maybe('get_call', {'call_id': callId});

  @override
  Future<CallModel?> ringing() => _maybe('get_ringing_call');

  @override
  Future<CallModel> start(String callId, String userId, CallType type) => _one(
    'start_call',
    {'call_id': callId, 'target': userId, 'kind': type.name},
  );

  @override
  Future<CallModel> accept(String callId) =>
      _one('accept_call', {'call_id': callId});

  @override
  Future<CallModel> invite(String callId, String userId) =>
      _one('invite_to_call', {'call_id': callId, 'target': userId});

  @override
  Future<CallModel> end(String callId) => _one('end_call', {'call_id': callId});

  @override
  Future<CallModel> keepAlive(String callId) =>
      _one('keep_call_alive', {'call_id': callId});

  @override
  Future<void> clear() => guardRequest(() => _client.rpc<void>('clear_calls'));

  @override
  Future<List<Map<String, dynamic>>> relays(String callId) async {
    try {
      final response = await _client.functions
          .invoke('call-servers', body: {'call_id': callId})
          .timeout(const Duration(seconds: 6));
      final servers = (response.data as Map)['iceServers'] as List;
      return [
        for (final server in servers) Map<String, dynamic>.from(server as Map),
      ];
    } on Object catch (error) {
      debugPrint('No relay for this call: ${error.runtimeType}');
      return const [];
    }
  }

  @override
  Stream<String?> changes(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<String?> controller;
    void emit(String? callId) {
      if (!controller.isClosed) controller.add(callId);
    }

    controller = StreamController<String?>(
      onListen: () {
        channel = _client
            .channel(
              'calls:$userId',
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(
              event: 'changed',
              callback: (message) {
                final body = message['payload'] ?? message;
                final id = body is Map ? body['call_id'] : null;
                emit(id is String ? id : null);
              },
            )
            .subscribe((status, _) {
              if (status == RealtimeSubscribeStatus.subscribed) emit(null);
            });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }

  @override
  CallLink link(String callId) => _SupabaseCallLink(_client, callId);
}

class _SupabaseCallLink implements CallLink {
  _SupabaseCallLink(this._client, String callId) {
    void receive(Map<String, dynamic> message) {
      final body = message['payload'] ?? message;
      if (body is Map && !_signals.isClosed) {
        _signals.add(Map<String, dynamic>.from(body));
      }
    }

    _channel = _client
        .channel(
          'call:$callId',
          opts: const RealtimeChannelConfig(private: true),
        )
        .onBroadcast(event: 'signal', callback: receive)
        .onBroadcast(event: 'group', callback: receive)
        .subscribe((status, _) {
          _isOpen = status == RealtimeSubscribeStatus.subscribed;
        });
  }

  final SupabaseClient _client;
  final _signals = StreamController<CallSignal>();
  late final RealtimeChannel _channel;
  bool _isOpen = false;

  @override
  Stream<CallSignal> get signals => _signals.stream;

  @override
  bool send(CallSignal signal, {bool isGroup = false}) {
    if (!_isOpen) return false;
    unawaited(
      _channel.sendBroadcastMessage(
        event: isGroup ? 'group' : 'signal',
        payload: signal,
      ),
    );
    return true;
  }

  @override
  Future<void> close() async {
    _isOpen = false;
    unawaited(_signals.close());
    await _client.removeChannel(_channel);
  }
}
