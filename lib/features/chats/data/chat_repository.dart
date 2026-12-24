import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../models/user_model.dart';
import '../../../services/supabase_service.dart';

/// Conversations and the chat list. Messages are in `features/messages`.
abstract interface class ChatRepository {
  /// Every conversation with at least one message.
  Future<List<ChatModel>> fetchAll();

  /// Null when it does not exist or belongs to other people.
  Future<ChatModel?> fetch(String chatId);

  /// The conversation with a friend, made on first use.
  Future<ChatModel> open(String userId);

  /// Leaves a flag as it is when it is null.
  Future<void> setFlags(
    String chatId, {
    bool? pinned,
    bool? archived,
    bool? muted,
  });

  Future<void> archiveAll({required bool archived});

  /// Clears one conversation, or all of them, for the signed-in person only.
  Future<void> clear([String? chatId]);

  /// Clears one conversation and takes it off the list until the next message.
  Future<void> delete(String chatId);

  /// Tells the senders that this device received their messages.
  Future<void> markDelivered();

  Future<void> markRead(String chatId, int upToSeq);

  /// The id of a conversation that changed. Null after every (re)connect,
  /// because anything may have changed in between.
  Stream<String?> inbox(String userId);
}

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => SupabaseChatRepository(ref.watch(supabaseClientProvider)),
);

final RegExp uuidPattern = RegExp(
  r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
);

/// The other person of a conversation or a call. [json] is null when they may
/// not be named any more.
UserModel readPeer(
  SupabaseClient client,
  String id,
  Map<String, dynamic>? json,
) => UserModel(
  id: id,
  name: json?['display_name'] as String? ?? '',
  username: json?['username'] as String? ?? '',
  phone: '',
  about: json?['bio'] as String? ?? '',
  avatar: switch (json?['avatar_path']) {
    final String path =>
      client.storage.from(SupabaseConfig.avatarsBucket).getPublicUrl(path),
    _ => '',
  },
);

class SupabaseChatRepository implements ChatRepository {
  const SupabaseChatRepository(this._client);

  final SupabaseClient _client;

  ChatModel _read(Map<String, dynamic> json) {
    final peer = json['peer'] as Map<String, dynamic>?;
    int number(String key) => (json[key] as num? ?? 0).toInt();
    return ChatModel(
      id: json['id'] as String,
      peer: readPeer(_client, json['peer_id'] as String, peer),
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
      version: number('version'),
      canSeePresence: json['peer_can_see_presence'] == true,
      canWrite: json['can_write'] == true,
      isListed: json['is_listed'] != false,
      isPinned: json['is_pinned'] == true,
      isMuted: json['is_muted'] == true,
      isArchived: json['is_archived'] == true,
      unreadCount: number('unread'),
      lastReadSeq: number('last_read_seq'),
      clearedSeq: number('cleared_seq'),
      peerDeliveredSeq: number('peer_delivered_seq'),
      peerReadSeq: number('peer_read_seq'),
      lastMessage: switch (json['last_message']) {
        final Map<String, dynamic> message => MessageModel.fromJson(message),
        _ => null,
      },
    );
  }

  @override
  Future<List<ChatModel>> fetchAll() => guardRequest(() async {
    final rows = await _client.rpc<List<dynamic>>('get_conversations');
    return [for (final row in rows) _read(row as Map<String, dynamic>)];
  });

  @override
  Future<ChatModel?> fetch(String chatId) async {
    if (!uuidPattern.hasMatch(chatId)) return null;
    return guardRequest(() async {
      final row = await _client.rpc<Map<String, dynamic>?>(
        'get_conversation',
        params: {'conversation': chatId},
      );
      return row == null ? null : _read(row);
    });
  }

  @override
  Future<ChatModel> open(String userId) => guardRequest(
    () async => _read(
      await _client.rpc<Map<String, dynamic>>(
        'open_conversation',
        params: {'target': userId},
      ),
    ),
  );

  @override
  Future<void> setFlags(
    String chatId, {
    bool? pinned,
    bool? archived,
    bool? muted,
  }) => guardRequest(
    () => _client.rpc<void>(
      'set_conversation_flags',
      params: {
        'conversation': chatId,
        'pinned': pinned,
        'archived': archived,
        'muted': muted,
      },
    ),
  );

  @override
  Future<void> archiveAll({required bool archived}) => guardRequest(
    () => _client.rpc<void>(
      'archive_all_conversations',
      params: {'archived': archived},
    ),
  );

  @override
  Future<void> clear([String? chatId]) => guardRequest(
    () => _client.rpc<void>(
      'clear_conversation',
      params: {'conversation': chatId},
    ),
  );

  @override
  Future<void> delete(String chatId) => guardRequest(
    () => _client.rpc<void>(
      'delete_conversation',
      params: {'conversation': chatId},
    ),
  );

  @override
  Future<void> markDelivered() =>
      guardRequest(() => _client.rpc<void>('mark_delivered'));

  @override
  Future<void> markRead(String chatId, int upToSeq) => guardRequest(
    () => _client.rpc<void>(
      'mark_read',
      params: {'conversation': chatId, 'up_to_seq': upToSeq},
    ),
  );

  @override
  Stream<String?> inbox(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<String?> controller;
    void emit(String? chatId) {
      if (!controller.isClosed) controller.add(chatId);
    }

    controller = StreamController<String?>(
      onListen: () {
        channel = _client
            .channel(
              'inbox:$userId',
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(
              event: 'changed',
              callback: (message) {
                final body = message['payload'] ?? message;
                final id = body is Map ? body['conversation_id'] : null;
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
}
