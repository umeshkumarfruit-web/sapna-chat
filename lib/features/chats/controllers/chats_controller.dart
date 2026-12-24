import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/chat_repository.dart';

/// Which conversation changed, or null when any of them may have. The only
/// subscription to the inbox channel: every controller listens to this.
final inboxProvider = Provider<Stream<String?>>((ref) {
  final userId = ref.watch(userIdProvider);
  if (userId == null) return const Stream.empty();
  final events = StreamController<String?>.broadcast();
  final channel = ref
      .watch(chatRepositoryProvider)
      .inbox(userId)
      .listen(events.add);
  ref.onDispose(() {
    unawaited(channel.cancel());
    unawaited(events.close());
  });
  return events.stream;
});

final chatsProvider = AsyncNotifierProvider<ChatsController, List<ChatModel>>(
  ChatsController.new,
  retry: (_, _) => null,
);

/// The chat list: pinned first, then newest first. True gives the archive.
final chatRowsProvider = Provider.family<List<ChatModel>, bool>(
  (ref, archived) =>
      [
        for (final chat in ref.watch(chatsProvider).value ?? <ChatModel>[])
          // Chats that were opened but never written in are not listed.
          if (chat.isArchived == archived && chat.version > 0 && chat.isListed)
            chat,
      ]..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      }),
);

final chatProvider = Provider.family<ChatModel?, String>(
  (ref, id) =>
      ref.watch(chatsProvider).value?.where((c) => c.id == id).firstOrNull,
);

final unreadChatsProvider = Provider<int>(
  (ref) => ref
      .watch(chatRowsProvider(false))
      .where((chat) => chat.unreadCount > 0)
      .length,
);

class ChatsController extends AsyncNotifier<List<ChatModel>> {
  /// One action often sends several signals. They lead to one request.
  static const Duration _settle = Duration(milliseconds: 80);

  final Set<String> _changed = {};
  Timer? _timer;

  /// Only the latest answer about a chat, or about all of them, counts.
  final Map<String, int> _asked = {};
  int _askedAll = 0;

  /// The newest message of each chat that this device has acknowledged.
  final Map<String, int> _acknowledged = {};

  ChatRepository get _chats => ref.read(chatRepositoryProvider);

  @override
  Future<List<ChatModel>> build() async {
    _askedAll++;
    _changed.clear();
    _acknowledged.clear();
    if (ref.watch(userIdProvider) == null) return const [];
    final inbox = ref.watch(inboxProvider).listen((chatId) {
      if (chatId == null) {
        unawaited(refresh());
        return;
      }
      _changed.add(chatId);
      _timer ??= Timer(_settle, _reloadChanged);
    });
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
      unawaited(inbox.cancel());
    });
    final chats = await ref.watch(chatRepositoryProvider).fetchAll();
    _acknowledge(chats);
    return chats;
  }

  /// Reloads quietly. If that fails, the list that is already there stays.
  Future<void> refresh() async {
    final userId = ref.read(userIdProvider);
    final asked = ++_askedAll;
    try {
      if (state.isLoading) {
        try {
          await future;
        } on AppException {
          // It failed. This reload is the second chance.
        }
        if (!ref.mounted || asked != _askedAll) return;
      }
      final fresh = await _chats.fetchAll();
      if (!ref.mounted ||
          asked != _askedAll ||
          ref.read(userIdProvider) != userId) {
        return;
      }
      final known = {
        for (final chat in state.value ?? const <ChatModel>[]) chat.id: chat,
      };
      state = AsyncData([
        for (final chat in fresh)
          // A chat may have been reloaded while this answer was on its way.
          switch (known.remove(chat.id)) {
            final newer? when newer.version > chat.version => newer,
            final known => _keepRead(known, chat),
          },
        for (final chat in known.values)
          if (chat.version == 0) chat,
      ]);
      _acknowledge(fresh);
    } on AppException catch (error) {
      debugPrint('Chats not reloaded: ${error.type.name}');
    }
  }

  void _reloadChanged() {
    _timer = null;
    final ids = _changed.toList();
    _changed.clear();
    for (final id in ids) {
      unawaited(_reload(id));
    }
  }

  Future<void> _reload(String chatId) async {
    try {
      await ensure(chatId, reload: true);
    } on AppException catch (error) {
      debugPrint('Chat not reloaded: ${error.type.name}');
    }
  }

  /// The conversation, asked from the server when it is not in the list.
  Future<ChatModel?> ensure(String chatId, {bool reload = false}) async {
    if (state.isLoading) {
      try {
        await future;
      } on AppException {
        // The list failed. The one conversation may still load.
      }
      if (!ref.mounted) return null;
    }
    final known = state.value?.where((c) => c.id == chatId).firstOrNull;
    if (known != null && !reload) return known;
    final asked = _asked[chatId] = (_asked[chatId] ?? 0) + 1;
    final chat = await _chats.fetch(chatId);
    if (!ref.mounted || asked != _asked[chatId] || chat == null) return chat;
    put(chat);
    _acknowledge([chat]);
    return chat;
  }

  /// The conversation with a friend, made on first use.
  Future<ChatModel> open(String userId) async {
    final known = state.value?.where((c) => c.peer.id == userId).firstOrNull;
    if (known != null) return known;
    final chat = await _chats.open(userId);
    if (ref.mounted) put(chat);
    return chat;
  }

  void put(ChatModel chat) {
    final chats = state.value ?? const <ChatModel>[];
    final known = chats.where((c) => c.id == chat.id).firstOrNull;
    state = AsyncData([
      for (final c in chats)
        if (c.id != chat.id) c,
      _keepRead(known, chat),
    ]);
  }

  /// What was just read here stays read, also when [fresh] was on its way
  /// before the server knew.
  ChatModel _keepRead(ChatModel? known, ChatModel fresh) {
    if (known == null || known.lastReadSeq <= fresh.lastReadSeq) return fresh;
    final last = fresh.lastMessage?.seq ?? 0;
    return fresh.copyWith(
      lastReadSeq: known.lastReadSeq,
      unreadCount: last <= known.lastReadSeq ? 0 : null,
    );
  }

  /// Says "delivered" once per new message, for all chats in one request.
  void _acknowledge(List<ChatModel> chats) {
    final me = ref.read(userIdProvider);
    var isNews = false;
    for (final chat in chats) {
      final last = chat.lastMessage;
      if (last == null || last.senderId == me || chat.unreadCount == 0) {
        continue;
      }
      if (last.seq > (_acknowledged[chat.id] ?? 0)) {
        _acknowledged[chat.id] = last.seq;
        isNews = true;
      }
    }
    if (isNews) unawaited(_quietly('Delivery', _chats.markDelivered()));
  }

  Future<void> _quietly(String what, Future<void> request) async {
    try {
      await request;
    } on AppException catch (error) {
      debugPrint('$what not saved: ${error.type.name}');
    }
  }

  void _update(String chatId, ChatModel Function(ChatModel chat) change) {
    final chats = state.value;
    if (chats == null) return;
    state = AsyncData([for (final c in chats) c.id == chatId ? change(c) : c]);
  }

  /// Shows a saved message in the list without waiting for the signal.
  void showLast(MessageModel message) => _update(message.conversationId, (c) {
    final last = c.lastMessage;
    if (last != null && message.seq < last.seq) return c;
    return c.copyWith(
      isListed: true,
      lastMessage: () => message,
      updatedAt: last?.id == message.id ? null : message.sentAt,
    );
  });

  void markRead(String chatId, int upToSeq) {
    final chat = state.value?.where((c) => c.id == chatId).firstOrNull;
    if (chat == null || upToSeq <= chat.lastReadSeq) return;
    _update(chatId, (c) => c.copyWith(unreadCount: 0, lastReadSeq: upToSeq));
    unawaited(_quietly('Reading', _chats.markRead(chatId, upToSeq)));
  }

  /// Shows [change] at once and takes it back when saving fails.
  Future<void> _save(
    ChatModel chat,
    ChatModel Function(ChatModel chat) change,
    ChatModel Function(ChatModel chat) undo,
    Future<void> Function() request,
  ) async {
    _update(chat.id, change);
    try {
      await request();
    } on AppException {
      if (ref.mounted) _update(chat.id, undo);
      rethrow;
    }
  }

  Future<void> togglePin(ChatModel chat) => _save(
    chat,
    (c) => c.copyWith(isPinned: !chat.isPinned),
    (c) => c.copyWith(isPinned: chat.isPinned),
    () => _chats.setFlags(chat.id, pinned: !chat.isPinned),
  );

  Future<void> toggleMute(ChatModel chat) => _save(
    chat,
    (c) => c.copyWith(isMuted: !chat.isMuted),
    (c) => c.copyWith(isMuted: chat.isMuted),
    () => _chats.setFlags(chat.id, muted: !chat.isMuted),
  );

  /// Archiving also unpins.
  Future<void> toggleArchive(ChatModel chat) => _save(
    chat,
    (c) => c.copyWith(isArchived: !chat.isArchived, isPinned: false),
    (c) => c.copyWith(isArchived: chat.isArchived, isPinned: chat.isPinned),
    () => _chats.setFlags(chat.id, archived: !chat.isArchived, pinned: false),
  );

  Future<void> clear(String chatId) async {
    await _chats.clear(chatId);
    if (ref.mounted) await _reload(chatId);
  }

  Future<void> delete(String chatId) async {
    await _chats.delete(chatId);
    if (ref.mounted) await _reload(chatId);
  }

  Future<void> clearAll() async {
    await _chats.clear();
    if (ref.mounted) await refresh();
  }

  Future<void> archiveAll({required bool archived}) async {
    await _chats.archiveAll(archived: archived);
    if (ref.mounted) await refresh();
  }
}
