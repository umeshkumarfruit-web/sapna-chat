import 'dart:async';

import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/chats/data/chat_repository.dart';
import 'package:sapna_chat/features/media_sharing/data/chat_media_repository.dart';
import 'package:sapna_chat/features/messages/data/message_repository.dart';
import 'package:sapna_chat/models/chat_model.dart';
import 'package:sapna_chat/models/message_model.dart';

import 'fake_people.dart';

class _Member {
  int readSeq = 0;
  int deliveredSeq = 0;
  int clearedSeq = 0;
  int removedSeq = 0;
  DateTime? deliveredAt;
  DateTime? readAt;
  bool pinned = false;
  bool archived = false;
  bool muted = false;
}

class _Conversation {
  _Conversation(this.id, String a, String b)
    : members = {a: _Member(), b: _Member()};

  final String id;
  final Map<String, _Member> members;
  final List<MessageModel> messages = [];
  int version = 0;

  String peerOf(String me) => members.keys.firstWhere((id) => id != me);
}

/// The chat part of the small server in memory: two sides of each
/// conversation, with the rules of the database functions.
/// `supabase/tests` checks the real ones.
class FakeChats {
  FakeChats(this.people);

  /// 'u1' has an unread chat with a friend, a read-only one with someone who
  /// is no friend any more, and an archived one.
  factory FakeChats.sample(FakePeople people) {
    final chats = FakeChats(people);
    final day = DateTime.now().subtract(const Duration(days: 2));
    chats
      .._conversations['c-naina'] = _Conversation('c-naina', 'u1', 'p-naina')
      .._conversations['c-omar'] = _Conversation('c-omar', 'u1', 'p-omar')
      .._conversations['c-leela'] = _Conversation('c-leela', 'u1', 'p-leela')
      ..write('c-omar', 'p-omar', 'Thanks for the notes', at: day)
      ..write('c-leela', 'u1', 'See you in Pune', at: day)
      ..write('c-naina', 'u1', 'Did you book the train?', at: day)
      ..write('c-naina', 'p-naina', 'Window seats, both of them')
      ..write('c-naina', 'p-naina', 'Bring tea');
    chats._conversations['c-omar']!.members['u1']!.readSeq = 1;
    chats._conversations['c-naina']!.members['u1']!.readSeq = 1;
    chats._conversations['c-leela']!.members['u1']!.archived = true;
    return chats;
  }

  final FakePeople people;
  final Map<String, _Conversation> _conversations = {};
  final Map<String, Set<String>> _hidden = {};
  final Map<String, StreamController<String?>> inboxes = {};
  final Map<(String, String), FakeTyping> typing = {};
  final Set<String> files = {};

  /// Makes the next calls fail.
  AppErrorType? failure;

  /// Loses this many answers to `send` after the message was saved.
  int lostAnswers = 0;
  int sends = 0;
  int deliveries = 0;
  int reads = 0;
  int _nextId = 1;

  bool _canWrite(_Conversation chat) {
    final [a, b] = chat.members.keys.toList();
    return people.friendships.any((f) => {f.$1, f.$2}.containsAll([a, b]));
  }

  void _signal(_Conversation chat) {
    for (final id in chat.members.keys) {
      inboxes[id]?.add(chat.id);
    }
  }

  void reconnect(String userId) => inboxes[userId]?.add(null);

  /// Someone writes, without going through the app.
  MessageModel write(
    String chatId,
    String senderId,
    String text, {
    String? id,
    DateTime? at,
    MessageModel? from,
  }) {
    final chat = _conversations[chatId]!;
    final message = MessageModel(
      id: id ?? 'm${_nextId++}',
      conversationId: chatId,
      senderId: senderId,
      sentAt: at ?? DateTime.now(),
      type: from?.type ?? MessageType.text,
      text: text,
      seq: chat.messages.length + 1,
      version: ++chat.version,
      media: from?.media,
      reply: from?.reply,
      storyReply: from?.storyReply,
      isForwarded: from?.isForwarded ?? false,
    );
    chat.messages.add(message);
    chat.members[senderId]!
      ..readSeq = message.seq
      ..deliveredSeq = message.seq;
    _signal(chat);
    return message;
  }

  List<MessageModel> stored(String chatId) => _conversations[chatId]!.messages;
  int readBy(String userId, String chatId) =>
      _conversations[chatId]!.members[userId]!.readSeq;

  void markDeliveredTo(String userId, String chatId, {DateTime? at}) {
    final chat = _conversations[chatId]!;
    chat.members[userId]!
      ..deliveredAt = at
      ..deliveredSeq = chat.messages.length;
    _signal(chat);
  }

  void markReadBy(String userId, String chatId, {DateTime? at}) {
    final chat = _conversations[chatId]!;
    chat.members[userId]!
      ..readAt = at
      ..readSeq = chat.messages.length
      ..deliveredSeq = chat.messages.length;
    _signal(chat);
  }

  Future<T> _call<T>(T Function() answer) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (failure case final type?) throw AppException(type);
    return answer();
  }

  _Conversation _open(String chatId, {bool write = false}) {
    final chat = _conversations[chatId];
    if (chat == null) {
      throw const AppException(AppErrorType.conversationUnavailable);
    }
    if (write && !_canWrite(chat)) {
      throw const AppException(AppErrorType.messagingUnavailable);
    }
    return chat;
  }

  List<MessageModel> _visible(_Conversation chat, String me) => [
    for (final m in chat.messages)
      if (m.seq > chat.members[me]!.clearedSeq &&
          !(_hidden[me]?.contains(m.id) ?? false))
        m,
  ];

  ChatModel _view(_Conversation chat, String me) {
    final mine = chat.members[me]!;
    final peerId = chat.peerOf(me);
    final visible = _visible(chat, me);
    return ChatModel(
      id: chat.id,
      peer: people.users[peerId]!,
      updatedAt: chat.messages.lastOrNull?.sentAt ?? DateTime.now(),
      version: chat.version,
      canSeePresence: people.visiblePresence.contains(peerId),
      canWrite: _canWrite(chat),
      isListed: chat.messages.length > mine.removedSeq,
      isPinned: mine.pinned,
      isMuted: mine.muted,
      isArchived: mine.archived,
      unreadCount: visible
          .where((m) => m.senderId != me && m.seq > mine.readSeq)
          .length,
      lastReadSeq: mine.readSeq,
      clearedSeq: mine.clearedSeq,
      peerDeliveredSeq: chat.members[peerId]!.deliveredSeq,
      peerReadSeq: chat.members[peerId]!.readSeq,
      lastMessage: visible.lastOrNull,
    );
  }

  /// Replaces a message and gives it a new version.
  MessageModel _save(
    String me,
    String id, {
    String? text,
    Map<String, String>? reactions,
    bool deleted = false,
  }) {
    final chat = _conversations.values.firstWhere(
      (c) => c.messages.any((m) => m.id == id),
    );
    final i = chat.messages.indexWhere((m) => m.id == id);
    final old = chat.messages[i];
    final saved = MessageModel(
      id: old.id,
      conversationId: old.conversationId,
      senderId: old.senderId,
      sentAt: old.sentAt,
      type: old.type,
      seq: old.seq,
      version: ++chat.version,
      text: deleted ? '' : text ?? old.text,
      media: deleted ? null : old.media,
      reply: deleted ? null : old.reply,
      reactions: deleted ? const {} : reactions ?? old.reactions,
      isEdited: text != null || old.isEdited,
      isDeleted: deleted,
      isForwarded: old.isForwarded,
    );
    chat.messages[i] = saved;
    _signal(chat);
    return saved;
  }

  ChatRepository chats(String me) => _Chats(this, me);
  MessageRepository messages(String me) => _Messages(this, me);
  ChatMediaRepository get media => _Media(this);
}

class _Chats implements ChatRepository {
  _Chats(this.server, this.me);
  final FakeChats server;
  final String me;

  @override
  Future<List<ChatModel>> fetchAll() => server._call(
    () => [
      for (final chat in server._conversations.values)
        if (chat.members.containsKey(me) && chat.version > 0)
          server._view(chat, me),
    ],
  );

  @override
  Future<ChatModel?> fetch(String chatId) => server._call(() {
    final chat = server._conversations[chatId];
    return chat == null || !chat.members.containsKey(me)
        ? null
        : server._view(chat, me);
  });

  @override
  Future<ChatModel> open(String userId) => server._call(() {
    final id = server._conversations.values
        .where((c) => c.members.keys.toSet().containsAll({me, userId}))
        .firstOrNull
        ?.id;
    final chat = server._conversations.putIfAbsent(
      id ?? 'c-$userId',
      () => _Conversation('c-$userId', me, userId),
    );
    if (id == null && !server._canWrite(chat)) {
      server._conversations.remove(chat.id);
      throw const AppException(AppErrorType.messagingUnavailable);
    }
    return server._view(chat, me);
  });

  @override
  Future<void> setFlags(
    String chatId, {
    bool? pinned,
    bool? archived,
    bool? muted,
  }) => server._call(() {
    final mine = server._open(chatId).members[me]!;
    mine
      ..pinned = pinned ?? mine.pinned
      ..archived = archived ?? mine.archived
      ..muted = muted ?? mine.muted;
    server.inboxes[me]?.add(chatId);
  });

  @override
  Future<void> archiveAll({required bool archived}) => server._call(() {
    for (final chat in server._conversations.values) {
      chat.members[me]?.archived = archived;
    }
  });

  @override
  Future<void> clear([String? chatId]) => server._call(() {
    for (final chat in server._conversations.values) {
      if (chatId != null && chat.id != chatId) continue;
      chat.members[me]
        ?..clearedSeq = chat.messages.length
        ..readSeq = chat.messages.length;
    }
  });

  @override
  Future<void> delete(String chatId) => server._call(() {
    final chat = server._open(chatId);
    chat.members[me]!
      ..clearedSeq = chat.messages.length
      ..readSeq = chat.messages.length
      ..removedSeq = chat.messages.length
      ..pinned = false
      ..archived = false;
  });

  @override
  Future<void> markDelivered() => server._call(() {
    server.deliveries++;
    for (final chat in server._conversations.values) {
      final mine = chat.members[me];
      if (mine == null || mine.deliveredSeq >= chat.messages.length) continue;
      mine.deliveredSeq = chat.messages.length;
      server._signal(chat);
    }
  });

  @override
  Future<void> markRead(String chatId, int upToSeq) => server._call(() {
    server.reads++;
    server._open(chatId).members[me]!
      ..readSeq = upToSeq
      ..deliveredSeq = upToSeq;
    server._signal(server._open(chatId));
  });

  @override
  Stream<String?> inbox(String userId) {
    final controller = StreamController<String?>();
    controller
      ..onListen = (() => controller.add(null))
      ..onCancel = () async {
        server.inboxes.remove(userId);
      };
    server.inboxes[userId] = controller;
    return controller.stream;
  }
}

class _Messages implements MessageRepository {
  _Messages(this.server, this.me);
  final FakeChats server;
  final String me;

  @override
  Future<List<MessageModel>> fetch(
    String chatId, {
    int? before,
    int limit = MessageRepository.pageSize,
  }) => server._call(
    () => server
        ._visible(server._open(chatId), me)
        .reversed
        .where((m) => before == null || m.seq < before)
        .take(limit)
        .toList(),
  );

  @override
  Future<List<MessageModel>> changes(String chatId, int version) =>
      server._call(
        () =>
            server
                ._visible(server._open(chatId), me)
                .where((m) => m.version > version)
                .toList()
              ..sort((a, b) => a.version.compareTo(b.version)),
      );

  @override
  Future<List<MessageModel>> search(
    String query, {
    String? chatId,
    DateTime? before,
  }) => server._call(
    () => [
      for (final chat in server._conversations.values)
        if (chatId == null || chat.id == chatId)
          for (final m in server._visible(chat, me).reversed)
            if (m.text.toLowerCase().contains(query.toLowerCase())) m,
    ],
  );

  @override
  Future<MessageModel> send(MessageModel message) => server._call(() {
    server.sends++;
    final chat = server._open(message.conversationId, write: true);
    final media = message.media;
    if (media != null && !server.files.contains(media.path)) {
      throw const AppException(AppErrorType.fileInvalid);
    }
    final saved =
        chat.messages.where((m) => m.id == message.id).firstOrNull ??
        server.write(chat.id, me, message.text, id: message.id, from: message);
    if (server.lostAnswers > 0) {
      server.lostAnswers--;
      throw const AppException(AppErrorType.network);
    }
    return saved;
  });

  @override
  Future<MessageModel> forward(
    String messageId, {
    required String newId,
    required String toChatId,
  }) => server._call(() {
    final chat = server._open(toChatId, write: true);
    final source = server._conversations.values
        .expand((c) => c.messages)
        .firstWhere((m) => m.id == messageId);
    return server.write(
      chat.id,
      me,
      source.text,
      id: newId,
      from: MessageModel(
        id: newId,
        conversationId: chat.id,
        senderId: me,
        sentAt: DateTime.now(),
        type: source.type,
        media: source.media,
        isForwarded: true,
      ),
    );
  });

  @override
  Future<MessageReceipt> receipt(String messageId) => server._call(() {
    final chat = server._conversations.values.firstWhere(
      (c) => c.messages.any((m) => m.id == messageId && m.senderId == me),
    );
    final seq = chat.messages.firstWhere((m) => m.id == messageId).seq;
    final peer = chat.members[chat.peerOf(me)]!;
    return MessageReceipt(
      deliveredAt: seq <= peer.deliveredSeq ? peer.deliveredAt : null,
      readAt: seq <= peer.readSeq ? peer.readAt : null,
    );
  });

  @override
  Future<MessageModel> edit(String messageId, String text) =>
      server._call(() => server._save(me, messageId, text: text));

  @override
  Future<MessageModel> deleteForEveryone(String messageId) =>
      server._call(() => server._save(me, messageId, deleted: true));

  @override
  Future<void> deleteForMe(List<String> messageIds) => server._call(() {
    (server._hidden[me] ??= {}).addAll(messageIds);
  });

  @override
  Future<MessageModel> react(String messageId, String? emoji) =>
      server._call(() {
        final old = server._conversations.values
            .expand((c) => c.messages)
            .firstWhere((m) => m.id == messageId);
        final reactions = {...old.reactions}..remove(me);
        if (emoji != null) reactions[me] = emoji;
        return server._save(me, messageId, reactions: reactions);
      });

  @override
  TypingLink typing(String chatId) =>
      server.typing[(me, chatId)] = FakeTyping();
}

class FakeTyping implements TypingLink {
  final signals = StreamController<bool>();
  final List<bool> sent = [];
  bool isClosed = false;

  @override
  Stream<bool> get peer => signals.stream;

  @override
  void send({required bool typing}) => sent.add(typing);

  @override
  Future<void> close() async => isClosed = true;
}

class _Media implements ChatMediaRepository {
  _Media(this.server);
  final FakeChats server;

  @override
  Future<void> upload(String path, MessageMedia media) => server._call(() {
    server.files.add(path);
  });

  @override
  Future<void> discard(String path) =>
      server._call(() => server.files.remove(path));

  @override
  Future<String> link(String path, {String? downloadName}) async =>
      throw const AppException(AppErrorType.network);
}
