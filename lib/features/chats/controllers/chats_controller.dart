import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../providers/app_providers.dart';
import '../../../services/mock/sample_users.dart';
import '../../../services/repositories/repositories.dart';

typedef ChatRow = ({ChatModel chat, MessageModel? last});

final chatsProvider = AsyncNotifierProvider<ChatsController, ChatSnapshot>(
  ChatsController.new,
);

/// Chats with their newest message: pinned first, then newest first.
final chatRowsProvider = Provider.family<List<ChatRow>, bool>((ref, archived) {
  final data = ref.watch(chatsProvider).value;
  if (data == null) return const [];
  final rows = [
    for (final chat in data.chats)
      if (chat.isArchived == archived)
        (chat: chat, last: data.messages[chat.id]?.lastOrNull),
  ];
  final oldest = DateTime.fromMillisecondsSinceEpoch(0);
  rows.sort((a, b) {
    if (a.chat.isPinned != b.chat.isPinned) return a.chat.isPinned ? -1 : 1;
    return (b.last?.sentAt ?? oldest).compareTo(a.last?.sentAt ?? oldest);
  });
  return rows;
});

final chatProvider = Provider.family<ChatModel?, String>(
  (ref, id) => ref
      .watch(chatsProvider)
      .value
      ?.chats
      .where((chat) => chat.id == id)
      .firstOrNull,
);

final messagesProvider = Provider.family<List<MessageModel>, String>(
  (ref, id) => ref.watch(chatsProvider).value?.messages[id] ?? const [],
);

final unreadChatsProvider = Provider<int>(
  (ref) => ref
      .watch(chatRowsProvider(false))
      .where((row) => row.chat.unreadCount > 0)
      .length,
);

/// Holds chats in memory. Every change here is a local preview: nothing leaves
/// the device, and a restart brings the sample data back.
class ChatsController extends AsyncNotifier<ChatSnapshot> {
  int _nextId = 0;

  @override
  Future<ChatSnapshot> build() =>
      ref.watch(chatRepositoryProvider).fetchChats();

  String _newId() => 'local${_nextId++}';

  void _updateChat(String id, ChatModel Function(ChatModel chat) change) {
    final data = state.value;
    if (data == null) return;
    state = AsyncData(
      ChatSnapshot(
        messages: data.messages,
        chats: [for (final c in data.chats) c.id == id ? change(c) : c],
      ),
    );
  }

  void _updateMessages(
    String chatId,
    List<MessageModel> Function(List<MessageModel> messages) change,
  ) {
    final data = state.value;
    if (data == null) return;
    state = AsyncData(
      ChatSnapshot(
        chats: data.chats,
        messages: {
          ...data.messages,
          chatId: change(data.messages[chatId] ?? const []),
        },
      ),
    );
  }

  void _updateMessage(
    String chatId,
    String messageId,
    MessageModel Function(MessageModel message) change,
  ) => _updateMessages(
    chatId,
    (list) => [for (final m in list) m.id == messageId ? change(m) : m],
  );

  void markRead(String id) =>
      _updateChat(id, (c) => c.copyWith(unreadCount: 0));
  void togglePin(String id) =>
      _updateChat(id, (c) => c.copyWith(isPinned: !c.isPinned));
  void toggleMute(String id) =>
      _updateChat(id, (c) => c.copyWith(isMuted: !c.isMuted));
  void toggleArchive(String id) => _updateChat(
    id,
    (c) => c.copyWith(isArchived: !c.isArchived, isPinned: false),
  );

  void _append(String chatId, MessageModel message) =>
      _updateMessages(chatId, (list) => [...list, message]);

  void sendText(String chatId, String text, {String? replyToId}) => _append(
    chatId,
    MessageModel(
      id: _newId(),
      senderId: SampleUsers.meId,
      sentAt: DateTime.now(),
      text: text,
      replyToId: replyToId,
    ),
  );

  void sendImage(String chatId, Uint8List bytes, {String caption = ''}) =>
      _append(
        chatId,
        MessageModel(
          id: _newId(),
          senderId: SampleUsers.meId,
          sentAt: DateTime.now(),
          type: MessageType.image,
          imageBytes: bytes,
          text: caption,
        ),
      );

  void sendVoicePreview(String chatId, Duration length) => _append(
    chatId,
    MessageModel(
      id: _newId(),
      senderId: SampleUsers.meId,
      sentAt: DateTime.now(),
      type: MessageType.voice,
      voiceLength: length,
    ),
  );

  void sendDocumentPreview(String chatId) => _append(
    chatId,
    MessageModel(
      id: _newId(),
      senderId: SampleUsers.meId,
      sentAt: DateTime.now(),
      type: MessageType.document,
      fileName: 'Sample document.pdf',
      fileInfo: 'PDF · preview only',
    ),
  );

  void edit(String chatId, String messageId, String text) => _updateMessage(
    chatId,
    messageId,
    (m) => m.copyWith(text: text, isEdited: true),
  );

  /// Sets my reaction, or removes it when [emoji] is already mine.
  void react(String chatId, String messageId, String emoji) =>
      _updateMessage(chatId, messageId, (m) {
        final reactions = {...m.reactions};
        if (reactions[SampleUsers.meId] == emoji) {
          reactions.remove(SampleUsers.meId);
        } else {
          reactions[SampleUsers.meId] = emoji;
        }
        return m.copyWith(reactions: reactions);
      });

  void deleteForMe(String chatId, String messageId) => _updateMessages(
    chatId,
    (list) => [
      for (final m in list)
        if (m.id != messageId) m,
    ],
  );

  void deleteForEveryone(String chatId, String messageId) => _updateMessage(
    chatId,
    messageId,
    (m) => m.copyWith(isDeleted: true, reactions: const {}),
  );

  void forward(MessageModel message, Iterable<String> chatIds) {
    for (final id in chatIds) {
      _append(
        id,
        message.forwarded(
          id: _newId(),
          senderId: SampleUsers.meId,
          sentAt: DateTime.now(),
        ),
      );
    }
  }

  void clearChat(String chatId) => _updateMessages(chatId, (_) => const []);

  void clearAll() {
    final data = state.value;
    if (data == null) return;
    state = AsyncData(
      ChatSnapshot(
        chats: [for (final c in data.chats) c.copyWith(unreadCount: 0)],
        messages: const {},
      ),
    );
  }

  void setAllArchived({required bool archived}) {
    final data = state.value;
    if (data == null) return;
    state = AsyncData(
      ChatSnapshot(
        messages: data.messages,
        chats: [for (final c in data.chats) c.copyWith(isArchived: archived)],
      ),
    );
  }
}
