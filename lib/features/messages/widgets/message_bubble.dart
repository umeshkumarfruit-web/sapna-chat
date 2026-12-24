import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../../message_reactions/widgets/reaction_row.dart';
import '../../stories/widgets/story_quote_box.dart';
import 'message_content.dart';
import 'message_status_icon.dart';
import 'reply_quote.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.status,
    required this.isMine,
    required this.startsGroup,
    required this.onActions,
    required this.onReactions,
    this.isHighlighted = false,
    this.onTap,
    this.reply,
    this.replyName,
    this.onReplyTap,
    this.storyTitle = 'Story',
    this.onStoryTap,
    super.key,
  });

  final MessageModel message;
  final bool isMine;
  final bool startsGroup;
  final VoidCallback onActions;
  final MessageStatus status;

  /// Shows who reacted.
  final VoidCallback onReactions;

  /// Marked for a moment after a search or a tapped quote led here.
  final bool isHighlighted;
  final VoidCallback? onTap;
  final ReplyPreview? reply;
  final String? replyName;
  final VoidCallback? onReplyTap;

  /// Whose story the message answers.
  final String storyTitle;
  final VoidCallback? onStoryTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const round = Radius.circular(20);
    const tight = Radius.circular(6);
    final isImage =
        !message.isDeleted &&
        (message.type == MessageType.image ||
            message.type == MessageType.video);

    final bubble = Material(
      color: isHighlighted
          ? Color.alphaBlend(
              AppColors.primary.withValues(alpha: 0.28),
              palette.receivedBubble,
            )
          : isMine
          ? palette.sentBubble
          : palette.receivedBubble,
      animationDuration: AppMotion.medium,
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
        onTap: onTap,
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
                if (message.isForwarded && !message.isDeleted)
                  const _ForwardedLabel(),
                if (reply != null && !message.isDeleted)
                  ReplyQuote(
                    name: replyName ?? 'Unknown',
                    reply: reply!,
                    onTap: onReplyTap,
                    margin: const EdgeInsets.only(bottom: 7),
                  ),
                if (message.storyReply case final quote?
                    when !message.isDeleted)
                  StoryQuoteBox(
                    title: storyTitle,
                    quote: quote,
                    onTap: onStoryTap,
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
                    child: _Meta(
                      message: message,
                      status: isMine ? status : null,
                    ),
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
                          child: ReactionRow(
                            reactions: message.reactions,
                            onTap: onReactions,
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
  const _Meta({required this.message, this.status});

  final MessageModel message;

  /// Set for my own messages.
  final MessageStatus? status;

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
      if (status case final status? when !message.isDeleted)
        MessageStatusIcon(status),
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
