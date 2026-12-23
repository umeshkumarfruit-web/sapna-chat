import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../providers/app_providers.dart';
import '../../../services/mock/sample_users.dart';
import '../../../shared/widgets/fade_slide_in.dart';
import '../../../shared/widgets/starfield.dart';
import 'message_bubble.dart';
import 'swipe_to_reply.dart';

class MessageList extends ConsumerWidget {
  const MessageList({
    required this.chat,
    required this.messages,
    required this.openedAt,
    required this.showPattern,
    required this.onActions,
    required this.onReply,
    required this.onReact,
    super.key,
  });

  final ChatModel chat;
  final List<MessageModel> messages;
  final DateTime openedAt;
  final bool showPattern;
  final ValueChanged<MessageModel> onActions;
  final ValueChanged<MessageModel> onReply;
  final void Function(MessageModel message, String emoji) onReact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(usersProvider);
    final byId = {for (final m in messages) m.id: m};
    final list = ListView.builder(
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      itemCount: messages.length,
      findChildIndexCallback: (key) {
        final id = (key as ValueKey<String>).value;
        final i = messages.indexWhere((m) => m.id == id);
        return i < 0 ? null : messages.length - 1 - i;
      },
      itemBuilder: (context, reversed) {
        final i = messages.length - 1 - reversed;
        final message = messages[i];
        final previous = i == 0 ? null : messages[i - 1];
        final newDay =
            previous == null ||
            DateLabels.day(previous.sentAt) != DateLabels.day(message.sentAt);
        final startsGroup = newDay || previous.senderId != message.senderId;
        final isMine = message.senderId == SampleUsers.meId;
        final reply = byId[message.replyToId];
        return Column(
          key: ValueKey(message.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay) _DateSeparator(DateLabels.day(message.sentAt)),
            Padding(
              padding: EdgeInsets.only(top: startsGroup ? 10 : 3),
              child: FadeSlideIn(
                enabled: message.sentAt.isAfter(openedAt),
                offset: const Offset(0, 22),
                child: SwipeToReply(
                  enabled: !message.isDeleted,
                  onReply: () => onReply(message),
                  child: MessageBubble(
                    message: message,
                    isMine: isMine,
                    startsGroup: startsGroup,
                    senderName: chat.isGroup && !isMine && startsGroup
                        ? users[message.senderId]?.name
                        : null,
                    sender: chat.isGroup && !isMine
                        ? users[message.senderId]
                        : null,
                    reply: reply,
                    replyName: reply == null
                        ? null
                        : reply.senderId == SampleUsers.meId
                        ? 'You'
                        : users[reply.senderId]?.name,
                    onActions: () => onActions(message),
                    onReact: (emoji) => onReact(message, emoji),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    if (!showPattern) return list;
    return Starfield(child: list);
  }
}

class _DateSeparator extends StatelessWidget {
  const _DateSeparator(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(
        color: context.palette.receivedBubble,
        shape: StadiumBorder(side: BorderSide(color: context.palette.divider)),
      ),
      child: Text(label, style: context.text.labelSmall),
    ),
  );
}
