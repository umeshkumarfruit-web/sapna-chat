import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/app_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/message_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/message_repository.dart';

/// What to look for. Without a conversation, in all of them.
typedef MessageQuery = ({String text, String? chatId});

@immutable
class MessageResults {
  const MessageResults({
    this.messages = const [],
    this.hasMore = false,
    this.isLoadingMore = false,
  });

  final List<MessageModel> messages;
  final bool hasMore;
  final bool isLoadingMore;
}

final messageSearchProvider = AsyncNotifierProvider.autoDispose
    .family<MessageSearchController, MessageResults, MessageQuery>(
      MessageSearchController.new,
      retry: (_, _) => null,
    );

class MessageSearchController extends AsyncNotifier<MessageResults> {
  MessageSearchController(this.query);

  static const int _pageSize = 30;
  final MessageQuery query;

  @override
  Future<MessageResults> build() async {
    final text = query.text.trim();
    if (text.length < 2 || ref.watch(userIdProvider) == null) {
      return const MessageResults();
    }
    // Waits for the next key before it asks the server.
    await Future<void>.delayed(AppConfig.searchDelay);
    if (!ref.mounted) return const MessageResults();
    final found = await ref
        .read(messageRepositoryProvider)
        .search(text, chatId: query.chatId);
    return MessageResults(messages: found, hasMore: found.length == _pageSize);
  }

  Future<void> loadMore() async {
    final now = state.value;
    if (now == null || !now.hasMore || now.isLoadingMore) return;
    state = AsyncData(
      MessageResults(
        messages: now.messages,
        hasMore: true,
        isLoadingMore: true,
      ),
    );
    try {
      final found = await ref
          .read(messageRepositoryProvider)
          .search(
            query.text.trim(),
            chatId: query.chatId,
            before: now.messages.last.sentAt,
          );
      if (!ref.mounted) return;
      state = AsyncData(
        MessageResults(
          messages: [...now.messages, ...found],
          hasMore: found.length == _pageSize,
        ),
      );
    } on AppException {
      // What is there stays. Scrolling asks again.
      if (ref.mounted) {
        state = AsyncData(
          MessageResults(messages: now.messages, hasMore: true),
        );
      }
    }
  }
}
