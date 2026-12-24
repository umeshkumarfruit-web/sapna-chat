import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../shared/components/action_sheet.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../contacts/widgets/live_presence.dart';
import '../../messages/widgets/message_status_icon.dart';
import '../controllers/chats_controller.dart';

enum _ChatAction { pin, mute, archive, read, clear, delete }

class ChatTile extends ConsumerWidget {
  const ChatTile({required this.chat, this.isSelected = false, super.key});

  final ChatModel chat;
  final bool isSelected;

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    final chats = ref.read(chatsProvider.notifier);
    final action = await showActionSheet<_ChatAction>(
      context,
      title: chat.title,
      actions: [
        if (chat.unreadCount > 0)
          const SheetAction(
            icon: Icons.mark_chat_read_outlined,
            label: 'Mark as read',
            value: _ChatAction.read,
          ),
        if (!chat.isArchived)
          SheetAction(
            icon: chat.isPinned
                ? Icons.push_pin_rounded
                : Icons.push_pin_outlined,
            label: chat.isPinned ? 'Unpin' : 'Pin to top',
            value: _ChatAction.pin,
          ),
        SheetAction(
          icon: chat.isMuted
              ? Icons.notifications_outlined
              : Icons.notifications_off_outlined,
          label: chat.isMuted ? 'Unmute' : 'Mute',
          value: _ChatAction.mute,
        ),
        SheetAction(
          icon: chat.isArchived
              ? Icons.unarchive_outlined
              : Icons.archive_outlined,
          label: chat.isArchived ? 'Unarchive' : 'Archive',
          value: _ChatAction.archive,
        ),
        const SheetAction(
          icon: Icons.delete_sweep_outlined,
          label: 'Clear chat',
          value: _ChatAction.clear,
          isDestructive: true,
        ),
        const SheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'Delete chat',
          value: _ChatAction.delete,
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    if (action == _ChatAction.clear &&
        !await AppFeedback.confirm(
          context,
          title: 'Clear this chat?',
          message:
              'All messages are removed for you. The other person keeps '
              'theirs.',
          action: 'Clear chat',
          destructive: true,
        )) {
      return;
    }
    if (!context.mounted) return;
    if (action == _ChatAction.delete &&
        !await AppFeedback.confirm(
          context,
          title: 'Delete this chat?',
          message:
              'The chat and its messages are removed for you. The other person '
              'keeps theirs, and a new message brings the chat back.',
          action: 'Delete chat',
          destructive: true,
        )) {
      return;
    }
    try {
      switch (action) {
        case _ChatAction.pin:
          await chats.togglePin(chat);
        case _ChatAction.mute:
          await chats.toggleMute(chat);
        case _ChatAction.archive:
          await chats.toggleArchive(chat);
        case _ChatAction.clear:
          await chats.clear(chat.id);
        case _ChatAction.delete:
          await chats.delete(chat.id);
          // Beside the list, on wide screens.
          if (isSelected && context.mounted) context.go(AppRoutes.chats);
        case _ChatAction.read:
          chats.markRead(chat.id, chat.lastMessage?.seq ?? 0);
      }
    } on AppException catch (error) {
      if (context.mounted) AppFeedback.show(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = chat.lastMessage;
    final palette = context.palette;
    final hasUnread = chat.unreadCount > 0;
    final isMine = last != null && last.senderId == ref.watch(userIdProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: isSelected ? palette.tint : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(AppRoutes.chat(chat.id)),
          onLongPress: () => _showActions(context, ref),
          onSecondaryTap: () => _showActions(context, ref),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              spacing: 13,
              children: [
                ContactAvatar(contact: chat.contact, size: 54),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Expanded(
                            child: Text(
                              chat.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleMedium,
                            ),
                          ),
                          if (last != null)
                            Text(
                              DateLabels.stamp(last.sentAt),
                              style: context.text.labelSmall?.copyWith(
                                color: hasUnread ? palette.accentText : null,
                                fontWeight: hasUnread ? FontWeight.w700 : null,
                              ),
                            ),
                        ],
                      ),
                      Row(
                        spacing: 5,
                        children: [
                          if (last != null && isMine && !last.isDeleted)
                            MessageStatusIcon(chat.statusOf(last)),
                          if (last != null) ?_typeIcon(context, last),
                          Expanded(
                            child: Text(
                              last?.summary ?? 'No messages',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(
                                fontSize: 14,
                                color: hasUnread
                                    ? palette.textPrimary
                                    : palette.textSecondary,
                                fontWeight: hasUnread ? FontWeight.w600 : null,
                              ),
                            ),
                          ),
                          if (chat.isMuted)
                            Icon(
                              Icons.notifications_off_rounded,
                              size: 16,
                              color: palette.textSecondary,
                              semanticLabel: 'Muted',
                            ),
                          if (chat.isPinned)
                            Icon(
                              Icons.push_pin_rounded,
                              size: 16,
                              color: palette.textSecondary,
                              semanticLabel: 'Pinned',
                            ),
                          if (hasUnread) _UnreadBadge(chat.unreadCount),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget? _typeIcon(BuildContext context, MessageModel last) {
    final icon = last.isDeleted
        ? Icons.block_rounded
        : switch (last.type) {
            MessageType.text || MessageType.system => null,
            MessageType.image => Icons.photo_outlined,
            MessageType.video => Icons.videocam_outlined,
            MessageType.voice => Icons.mic_rounded,
            MessageType.document => Icons.description_outlined,
          };
    return icon == null
        ? null
        : Icon(icon, size: 16, color: context.palette.textSecondary);
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$count unread',
    excludeSemantics: true,
    child: Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        color: AppColors.primary,
        shape: StadiumBorder(),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: context.text.labelMedium?.copyWith(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    ),
  );
}
