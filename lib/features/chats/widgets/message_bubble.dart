import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/message_model.dart';
import '../../../models/user_model.dart';
import '../../../services/mock/sample_users.dart';
import '../../../shared/widgets/app_avatar.dart';
import 'message_content.dart';
import 'message_status_icon.dart';
import 'reply_quote.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.isMine,
    required this.startsGroup,
    required this.onActions,
    required this.onReact,
    this.sender,
    this.senderName,
    this.reply,
    this.replyName,
    super.key,
  });

  final MessageModel message;
  final bool isMine;
  final bool startsGroup;
  final VoidCallback onActions;
  final ValueChanged<String> onReact;

  /// Set in group chats, where received messages show who wrote them.
  final UserModel? sender;
  final String? senderName;
  final MessageModel? reply;
  final String? replyName;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const round = Radius.circular(20);
    const tight = Radius.circular(6);
    final isImage = message.type == MessageType.image && !message.isDeleted;

    final bubble = Material(
      color: isMine ? palette.sentBubble : palette.receivedBubble,
      shape: RoundedRectangleBorder(
        side: isMine ? BorderSide.none : BorderSide(color: palette.divider),
        borderRadius: BorderRadius.only(
          topLeft: !isMine && startsGroup ? tight : round,
          topRight: isMine && startsGroup ? tight : round,
          bottomLeft: round,
          bottomRight: round,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onLongPress: onActions,
        onSecondaryTap: onActions,
        child: Padding(
          padding: isImage
              ? const EdgeInsets.all(5)
              : const EdgeInsets.fromLTRB(13, 9, 13, 8),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (senderName != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isImage ? 8 : 0,
                      isImage ? 4 : 0,
                      0,
                      4,
                    ),
                    child: Text(
                      senderName!,
                      style: context.text.labelMedium?.copyWith(
                        color: palette.accentText,
                      ),
                    ),
                  ),
                if (message.isForwarded && !message.isDeleted)
                  const _ForwardedLabel(),
                if (reply != null && !message.isDeleted)
                  ReplyQuote(
                    name: replyName ?? 'Unknown',
                    message: reply!,
                    margin: const EdgeInsets.only(bottom: 7),
                  ),
                MessageContent(message: message, isMine: isMine),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      8,
                      3,
                      isImage ? 7 : 0,
                      isImage ? 3 : 0,
                    ),
                    child: _Meta(message: message, isMine: isMine),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) => Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sender != null)
            SizedBox(
              width: 38,
              child: startsGroup
                  ? Align(
                      alignment: Alignment.topLeft,
                      child: AppAvatar.user(
                        sender!,
                        size: 30,
                        showStatus: false,
                      ),
                    )
                  : null,
            ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(constraints.maxWidth * 0.78, 460),
            ),
            child: message.reactions.isEmpty
                ? bubble
                : Column(
                    crossAxisAlignment: isMine
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      bubble,
                      Transform.translate(
                        offset: const Offset(0, -5),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: _Reactions(
                            reactions: message.reactions,
                            onTap: onReact,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.message, required this.isMine});

  final MessageModel message;
  final bool isMine;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      Text(
        [
          if (message.isEdited && !message.isDeleted) 'Edited',
          DateLabels.time(message.sentAt),
        ].join(' · '),
        style: context.text.labelSmall?.copyWith(
          color: context.palette.textPrimary.withValues(alpha: 0.66),
        ),
      ),
      if (isMine && !message.isDeleted) MessageStatusIcon(message.status),
    ],
  );
}

class _ForwardedLabel extends StatelessWidget {
  const _ForwardedLabel();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(
          Icons.forward_rounded,
          size: 15,
          color: context.palette.textSecondary,
        ),
        Text('Forwarded', style: context.text.labelSmall),
      ],
    ),
  );
}

class _Reactions extends StatelessWidget {
  const _Reactions({required this.reactions, required this.onTap});

  final Map<String, String> reactions;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final emoji in reactions.values) {
      counts[emoji] = (counts[emoji] ?? 0) + 1;
    }
    final mine = reactions[SampleUsers.meId];
    return Wrap(
      spacing: 4,
      children: [
        for (final MapEntry(key: emoji, value: count) in counts.entries)
          Material(
            color: emoji == mine
                ? context.palette.tint
                : context.palette.surface,
            shape: StadiumBorder(
              side: BorderSide(
                color: emoji == mine
                    ? context.colors.secondary
                    : context.palette.divider,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onTap(emoji),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  count > 1 ? '$emoji $count' : emoji,
                  style: context.text.labelMedium?.copyWith(height: 1.15),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
