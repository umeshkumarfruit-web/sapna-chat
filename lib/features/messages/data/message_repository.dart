import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/message_model.dart';
import '../../../services/supabase_service.dart';

abstract interface class MessageRepository {
  static const int pageSize = 40;
  static const int maxPageSize = 200;

  /// One page, newest first. [before] continues with older messages.
  Future<List<MessageModel>> fetch(
    String chatId, {
    int? before,
    int limit = pageSize,
  });

  /// Everything that changed after [version], oldest change first.
  Future<List<MessageModel>> changes(String chatId, int version);

  /// Newest first, in one conversation or in all of them.
  Future<List<MessageModel>> search(
    String query, {
    String? chatId,
    DateTime? before,
  });

  /// Safe to repeat: the id decides whether it is the same message. A file must
  /// be uploaded first.
  Future<MessageModel> send(MessageModel message);

  Future<MessageModel> forward(
    String messageId, {
    required String newId,
    required String toChatId,
  });

  Future<MessageModel> edit(String messageId, String text);
  Future<MessageModel> deleteForEveryone(String messageId);
  Future<void> deleteForMe(List<String> messageIds);

  /// Sets my reaction, or takes it back when [emoji] is null.
  Future<MessageModel> react(String messageId, String? emoji);

  /// When a message of mine arrived and was read.
  Future<MessageReceipt> receipt(String messageId);

  /// The typing signals of one conversation. Nothing about them is stored.
  TypingLink typing(String chatId);
}

/// An open line for typing signals.
abstract interface class TypingLink {
  /// True when the other person types, false when they stop.
  Stream<bool> get peer;
  void send({required bool typing});
  Future<void> close();
}

final messageRepositoryProvider = Provider<MessageRepository>(
  (ref) => SupabaseMessageRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseMessageRepository implements MessageRepository {
  const SupabaseMessageRepository(this._client);

  final SupabaseClient _client;

  Future<List<MessageModel>> _list(String name, Map<String, Object?> params) =>
      guardRequest(() async {
        final rows = await _client.rpc<List<dynamic>>(name, params: params);
        return [
          for (final row in rows)
            MessageModel.fromJson(row as Map<String, dynamic>),
        ];
      });

  Future<MessageModel> _one(String name, Map<String, Object?> params) =>
      guardRequest(
        () async => MessageModel.fromJson(
          await _client.rpc<Map<String, dynamic>>(name, params: params),
        ),
      );

  @override
  Future<List<MessageModel>> fetch(
    String chatId, {
    int? before,
    int limit = MessageRepository.pageSize,
  }) => _list('get_messages', {
    'conversation': chatId,
    'before_seq': before,
    'page_size': limit,
  });

  @override
  Future<List<MessageModel>> changes(String chatId, int version) async {
    final all = <MessageModel>[];
    while (true) {
      final page = await _list('get_message_changes', {
        'conversation': chatId,
        'since_version': all.lastOrNull?.version ?? version,
        'page_size': MessageRepository.maxPageSize,
      });
      all.addAll(page);
      if (page.length < MessageRepository.maxPageSize) return all;
    }
  }

  @override
  Future<List<MessageModel>> search(
    String query, {
    String? chatId,
    DateTime? before,
  }) => _list('search_messages', {
    'query': query,
    'conversation': chatId,
    'before_time': before?.toUtc().toIso8601String(),
  });

  @override
  Future<MessageModel> send(MessageModel message) {
    if (message.storyReply?.story case final story?) {
      return _one('reply_to_story', {
        'message_id': message.id,
        'conversation': message.conversationId,
        'story_id': story.id,
        'content': message.text,
      });
    }
    final media = message.media;
    return _one('send_message', {
      'message_id': message.id,
      'conversation': message.conversationId,
      'message_type': message.type.value,
      'content': message.text,
      'reply_to': message.reply?.id,
      'media': media == null
          ? null
          : {
              'extension': media.path.split('.').last,
              'file_name': media.fileName,
              'width': media.width,
              'height': media.height,
              'duration_ms': media.duration?.inMilliseconds,
              if (media.waveform.isNotEmpty) 'waveform': media.waveform,
            },
    });
  }

  @override
  Future<MessageModel> forward(
    String messageId, {
    required String newId,
    required String toChatId,
  }) => _one('forward_message', {
    'message_id': messageId,
    'new_message_id': newId,
    'conversation': toChatId,
  });

  @override
  Future<MessageModel> edit(String messageId, String text) =>
      _one('edit_message', {'message_id': messageId, 'content': text});

  @override
  Future<MessageModel> deleteForEveryone(String messageId) =>
      _one('delete_message_for_everyone', {'message_id': messageId});

  @override
  Future<void> deleteForMe(List<String> messageIds) => guardRequest(
    () => _client.rpc<void>(
      'delete_messages_for_me',
      params: {'message_ids': messageIds},
    ),
  );

  @override
  Future<MessageModel> react(String messageId, String? emoji) =>
      _one('set_reaction', {'message_id': messageId, 'emoji': emoji});

  @override
  Future<MessageReceipt> receipt(String messageId) => guardRequest(
    () async => MessageReceipt.fromJson(
      await _client.rpc<Map<String, dynamic>>(
        'get_message_receipt',
        params: {'message_id': messageId},
      ),
    ),
  );

  @override
  TypingLink typing(String chatId) => _SupabaseTyping(_client, chatId);
}

class _SupabaseTyping implements TypingLink {
  _SupabaseTyping(this._client, String chatId) {
    _channel = _client
        .channel(
          'typing:$chatId',
          opts: const RealtimeChannelConfig(private: true),
        )
        .onBroadcast(
          event: 'typing',
          callback: (message) {
            final body = message['payload'] ?? message;
            if (!_peer.isClosed) _peer.add(body is Map && body['on'] == true);
          },
        )
        .subscribe((status, _) {
          _isOpen = status == RealtimeSubscribeStatus.subscribed;
        });
  }

  final SupabaseClient _client;
  final _peer = StreamController<bool>();
  late final RealtimeChannel _channel;
  bool _isOpen = false;

  @override
  Stream<bool> get peer => _peer.stream;

  @override
  void send({required bool typing}) {
    if (!_isOpen) return;
    unawaited(
      _channel.sendBroadcastMessage(event: 'typing', payload: {'on': typing}),
    );
  }

  @override
  Future<void> close() async {
    unawaited(_peer.close());
    await _client.removeChannel(_channel);
  }
}
