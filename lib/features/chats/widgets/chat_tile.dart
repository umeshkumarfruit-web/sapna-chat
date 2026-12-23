import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../../../providers/app_providers.dart';
import '../../../services/mock/sample_users.dart';
import '../../../shared/components/action_sheet.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../controllers/chats_controller.dart';
import 'message_status_icon.dart';

enum _ChatAction { pin, mute, archive, read }

class ChatTile extends ConsumerWidget {
  const ChatTile({required this.row, this.isSelected = false, super.key});

  final ChatRow row;
  final bool isSelected;

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    final chat = row.chat;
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
      ],
    );
    switch (action) {
      case _ChatAction.pin:
        chats.togglePin(chat.id);
      case _ChatAction.mute:
        chats.toggleMute(chat.id);
      case _ChatAction.archive:
        chats.toggleArchive(chat.id);
      case _ChatAction.read:
        chats.markRead(chat.id);
      case null:
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = row.chat;
    final last = row.last;
    final palette = context.palette;
    final users = ref.watch(usersProvider);
    final hasUnread = chat.unreadCount > 0;
    final isOnline =
        !chat.isGroup && (users[chat.memberIds.first]?.isOnline ?? false);
    final sender = last == null || !chat.isGroup || last.isDeleted
        ? null
        : last.senderId == SampleUsers.meId
        ? null
        : users[last.senderId]?.firstName;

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
                AppAvatar(image: chat.avatar, isOnline: isOnline, size: 54),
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
                          if (last != null &&
                              last.senderId == SampleUsers.meId &&
                              !last.isDeleted)
                            MessageStatusIcon(last.status),
                          if (last != null) ?_typeIcon(context, last),
                          Expanded(
                            child: Text(
                              last == null
                                  ? 'No messages yet'
                                  : [?sender, last.summary].join(': '),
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
            MessageType.text => null,
            MessageType.image => Icons.photo_outlined,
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
