import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/message_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../chats/controllers/chats_controller.dart';
import '../controllers/message_search_controller.dart';

/// Messages that contain the words, as a sliver.
class MessageResultsSliver extends ConsumerWidget {
  const MessageResultsSliver({
    required this.query,
    required this.onOpen,
    super.key,
  });

  final MessageQuery query;
  final ValueChanged<MessageModel> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget line(Widget child) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: child),
      ),
    );
    final provider = messageSearchProvider(query);
    return switch (ref.watch(provider)) {
      AsyncValue(:final MessageResults value) =>
        value.messages.isEmpty
            ? line(
                Text(
                  query.text.trim().length < 2
                      ? 'Type at least two letters.'
                      : 'No message matches "${query.text.trim()}".',
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium,
                ),
              )
            : SliverList.builder(
                itemCount: value.messages.length + (value.hasMore ? 1 : 0),
                itemBuilder: (_, i) => i == value.messages.length
                    ? TextButton(
                        onPressed: value.isLoadingMore
                            ? null
                            : ref.read(provider.notifier).loadMore,
                        child: Text(
                          value.isLoadingMore ? 'Loading' : 'Show more',
                        ),
                      )
                    : _Result(
                        message: value.messages[i],
                        words: query.text.trim(),
                        showChat: query.chatId == null,
                        onTap: () => onOpen(value.messages[i]),
                      ),
              ),
      AsyncError(:final error) => line(
        Column(
          children: [
            Text(AppException.from(error).message, textAlign: TextAlign.center),
            TextButton(
              onPressed: () => ref.invalidate(provider),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
      _ => line(const CircularProgressIndicator(semanticsLabel: 'Searching')),
    };
  }
}

class _Result extends ConsumerWidget {
  const _Result({
    required this.message,
    required this.words,
    required this.showChat,
    required this.onTap,
  });

  final MessageModel message;
  final String words;
  final bool showChat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(chatProvider(message.conversationId));
    final isMine = message.senderId == ref.watch(userIdProvider);
    final author = isMine ? 'You' : chat?.title ?? '';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 2),
      onTap: onTap,
      title: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              showChat ? chat?.title ?? 'Chat' : author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall,
            ),
          ),
          Text(
            DateLabels.stamp(message.sentAt),
            style: context.text.labelSmall,
          ),
        ],
      ),
      subtitle: Text.rich(
        TextSpan(
          children: [
            if (showChat && isMine) const TextSpan(text: 'You: '),
            ..._marked(context),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// The words in bold, with a little of what comes before them.
  List<TextSpan> _marked(BuildContext context) {
    final text = message.text.replaceAll('\n', ' ');
    final at = text.toLowerCase().indexOf(words.toLowerCase());
    if (at < 0 || at + words.length > text.length) {
      return [TextSpan(text: text)];
    }
    final from = at > 30 ? at - 24 : 0;
    // Never cut an emoji in half.
    final start = from == 0 ? 0 : text.indexOf(' ', from).clamp(0, at);
    return [
      if (start > 0) const TextSpan(text: '… '),
      TextSpan(text: text.substring(start, at)),
      TextSpan(
        text: text.substring(at, at + words.length),
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: context.palette.accentText,
        ),
      ),
      TextSpan(text: text.substring(at + words.length)),
    ];
  }
}
