import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/message_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../chats/controllers/chats_controller.dart';
import '../data/message_repository.dart';
import 'outbox_controller.dart';

@immutable
class ConversationState {
  const ConversationState({
    this.messages = const [],
    this.hasOlder = false,
    this.isLoadingOlder = false,
    this.readUpTo = 0,
  });

  /// Oldest first, without gaps.
  final List<MessageModel> messages;
  final bool hasOlder;
  final bool isLoadingOlder;

  /// The last message that was read before the conversation was opened.
  final int readUpTo;

  ConversationState copyWith({
    List<MessageModel>? messages,
    bool? hasOlder,
    bool? isLoadingOlder,
  }) => ConversationState(
    messages: messages ?? this.messages,
    hasOlder: hasOlder ?? this.hasOlder,
    isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
    readUpTo: readUpTo,
  );
}

final conversationProvider = AsyncNotifierProvider.autoDispose
    .family<ConversationController, ConversationState, String>(
      ConversationController.new,
      retry: (_, _) => null,
    );

/// What the screen shows: saved messages, then the ones on their way.
final messagesProvider = Provider.autoDispose
    .family<List<MessageModel>, String>((ref, chatId) {
      final saved =
          ref.watch(conversationProvider(chatId)).value?.messages ??
          const <MessageModel>[];
      final waiting = ref.watch(outboxProvider.select((all) => all[chatId]));
      if (waiting == null || waiting.isEmpty) return saved;
      final ids = {for (final message in saved) message.id};
      return [
        ...saved,
        for (final message in waiting)
          if (!ids.contains(message.id)) message,
      ];
    });

class ConversationController extends AsyncNotifier<ConversationState> {
  ConversationController(this.chatId);

  final String chatId;

  /// Every change up to this one is here.
  int _version = 0;
  bool _isSyncing = false;
  bool _syncAgain = false;
  bool _isLoaded = false;

  MessageRepository get _repository => ref.read(messageRepositoryProvider);

  @override
  Future<ConversationState> build() async {
    _isLoaded = false;
    _isSyncing = false;
    _syncAgain = false;
    if (ref.watch(userIdProvider) == null) return const ConversationState();
    // Listening starts before loading, so nothing falls in between.
    final inbox = ref.watch(inboxProvider).listen((changed) {
      if (changed == null || changed == chatId) unawaited(_sync());
    });
    final saved = ref.watch(savedMessagesProvider).stream.listen((message) {
      if (message.conversationId == chatId) _merge([message]);
    });
    ref
      ..onDispose(inbox.cancel)
      ..onDispose(saved.cancel)
      ..listen(chatProvider(chatId).select((c) => c?.clearedSeq ?? 0), (
        _,
        cleared,
      ) {
        final now = state.value;
        if (now == null) return;
        state = AsyncData(
          now.copyWith(
            messages: [
              for (final m in now.messages)
                if (m.seq > cleared) m,
            ],
          ),
        );
      });

    final chat = await ref.read(chatsProvider.notifier).ensure(chatId);
    if (chat == null) {
      throw const AppException(AppErrorType.conversationUnavailable);
    }
    _version = chat.version;
    final page = await _repository.fetch(chatId);
    _isLoaded = true;
    if (_syncAgain) {
      _syncAgain = false;
      // After this first answer is in place.
      Timer.run(() {
        if (ref.mounted) unawaited(_sync());
      });
    }
    return ConversationState(
      messages: page.reversed.toList(),
      hasOlder: page.length == MessageRepository.pageSize,
      readUpTo: chat.lastReadSeq,
    );
  }

  /// Fetches what changed. Signals during a request lead to one more.
  Future<void> _sync() async {
    if (_isSyncing || !_isLoaded) {
      _syncAgain = true;
      return;
    }
    _isSyncing = true;
    try {
      do {
        _syncAgain = false;
        final changed = await _repository.changes(chatId, _version);
        if (!ref.mounted) return;
        if (changed.isNotEmpty) {
          _version = changed.last.version;
          _merge(changed);
        }
      } while (_syncAgain);
    } on AppException catch (error) {
      // The next signal, or the reconnect, asks for the same changes again.
      debugPrint('Messages not updated: ${error.type.name}');
    } finally {
      _isSyncing = false;
    }
  }

  void _merge(List<MessageModel> incoming) {
    final now = state.value;
    if (now == null) {
      _syncAgain = true;
      return;
    }
    final byId = {for (final m in now.messages) m.id: m};
    final oldest = now.messages.firstOrNull?.seq ?? 0;
    for (final message in incoming) {
      final known = byId[message.id];
      // Older pages that are not loaded yet bring their changes with them.
      if (known == null && now.hasOlder && message.seq < oldest) continue;
      if (known == null || message.version >= known.version) {
        byId[message.id] = message;
      }
    }
    state = AsyncData(
      now.copyWith(
        messages: byId.values.toList()..sort((a, b) => a.seq.compareTo(b.seq)),
      ),
    );
  }

  Future<void> loadOlder({int limit = MessageRepository.pageSize}) async {
    final now = state.value;
    if (now == null || !now.hasOlder || now.isLoadingOlder) return;
    state = AsyncData(now.copyWith(isLoadingOlder: true));
    try {
      final page = await _repository.fetch(
        chatId,
        before: now.messages.firstOrNull?.seq,
        limit: limit,
      );
      if (!ref.mounted) return;
      final latest = state.value!;
      final ids = {for (final m in latest.messages) m.id};
      state = AsyncData(
        latest.copyWith(
          messages: [
            for (final m in page.reversed)
              if (!ids.contains(m.id)) m,
            ...latest.messages,
          ],
          hasOlder: page.length == limit,
          isLoadingOlder: false,
        ),
      );
    } on AppException {
      if (ref.mounted) {
        state = AsyncData(state.value!.copyWith(isLoadingOlder: false));
      }
      rethrow;
    }
  }

  /// Loads back to [seq]. Returns whether that message is there.
  Future<bool> loadUntil(int seq) async {
    await future;
    while (ref.mounted) {
      final now = state.value!;
      if ((now.messages.firstOrNull?.seq ?? 0) <= seq || !now.hasOlder) break;
      if (now.isLoadingOlder) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      } else {
        await loadOlder(limit: MessageRepository.maxPageSize);
      }
    }
    return ref.mounted && state.value!.messages.any((m) => m.seq == seq);
  }

  /// Shows [preview] at once, then the server's answer, or [message] again when
  /// the request fails.
  Future<void> _change(
    MessageModel message,
    MessageModel preview,
    Future<MessageModel> Function() request,
  ) async {
    _merge([preview]);
    try {
      final saved = await request();
      if (!ref.mounted) return;
      _merge([saved]);
      ref.read(chatsProvider.notifier).showLast(saved);
    } on AppException {
      if (ref.mounted) _merge([message]);
      rethrow;
    }
  }

  Future<void> edit(MessageModel message, String text) => _change(
    message,
    message.copyWith(text: text, isEdited: true),
    () => _repository.edit(message.id, text),
  );

  /// Sets my reaction, or takes it back when [emoji] is already mine.
  Future<void> react(MessageModel message, String emoji) {
    final me = ref.read(userIdProvider)!;
    final remove = message.reactions[me] == emoji;
    final reactions = {...message.reactions}..remove(me);
    if (!remove) reactions[me] = emoji;
    return _change(
      message,
      message.copyWith(reactions: reactions),
      () => _repository.react(message.id, remove ? null : emoji),
    );
  }

  Future<void> deleteForEveryone(MessageModel message) => _change(
    message,
    message.copyWith(isDeleted: true, reactions: const {}),
    () => _repository.deleteForEveryone(message.id),
  );

  Future<void> deleteForMe(List<MessageModel> messages) async {
    final ids = {for (final m in messages) m.id};
    final now = state.value;
    if (now == null) return;
    state = AsyncData(
      now.copyWith(
        messages: [
          for (final m in now.messages)
            if (!ids.contains(m.id)) m,
        ],
      ),
    );
    try {
      await _repository.deleteForMe(ids.toList());
    } on AppException {
      if (ref.mounted) _merge(messages);
      rethrow;
    }
    // The chat list may have shown one of them.
    if (ref.mounted) {
      unawaited(ref.read(chatsProvider.notifier).refresh());
    }
  }

  /// Returns how many copies were sent.
  Future<int> forward(
    List<MessageModel> messages,
    Iterable<String> chatIds,
  ) async {
    var sent = 0;
    for (final toChatId in chatIds) {
      for (final message in messages) {
        final copy = await _repository.forward(
          message.id,
          newId: const Uuid().v4(),
          toChatId: toChatId,
        );
        sent++;
        if (!ref.mounted) return sent;
        ref.read(savedMessagesProvider).add(copy);
        ref.read(chatsProvider.notifier).showLast(copy);
      }
    }
    return sent;
  }
}
