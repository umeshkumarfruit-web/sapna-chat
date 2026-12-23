import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../models/chat_model.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';

enum ConversationMenu { profile, mute, wallpaper, clear }

class ConversationAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const ConversationAppBar({
    required this.chat,
    required this.onMenu,
    super.key,
  });

  final ChatModel chat;
  final ValueChanged<ConversationMenu> onMenu;

  @override
  Size get preferredSize => const Size.fromHeight(65);

  void _call(BuildContext context, CallType type) {
    if (chat.isGroup) {
      AppFeedback.comingLater(context, 'Group calling');
      return;
    }
    context.push(AppRoutes.call(chat.memberIds.first, type));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(usersProvider);
    final peer = chat.isGroup ? null : users[chat.memberIds.first];
    final isOnline = peer?.isOnline ?? false;
    final status = chat.isGroup
        ? [
            'You',
            for (final id in chat.memberIds) ?users[id]?.firstName,
          ].join(', ')
        : isOnline
        ? 'Online'
        : DateLabels.lastSeen(peer?.lastSeen);

    return AppBar(
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      leading: context.isCompact
          ? IconButton(
              tooltip: 'Back to chats',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go(AppRoutes.chats),
            )
          : null,
      titleSpacing: context.isCompact ? 0 : 16,
      title: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: peer == null
            ? null
            : () => context.push(AppRoutes.user(peer.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Row(
            spacing: 11,
            children: [
              AppAvatar(image: chat.avatar, isOnline: isOnline, size: 42),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall?.copyWith(
                        fontSize: 12.5,
                        color: isOnline ? context.palette.accentText : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Audio call',
          icon: const Icon(Icons.call_outlined),
          onPressed: () => _call(context, CallType.audio),
        ),
        IconButton(
          tooltip: 'Video call',
          icon: const Icon(Icons.videocam_outlined, size: 27),
          onPressed: () => _call(context, CallType.video),
        ),
        PopupMenuButton<ConversationMenu>(
          tooltip: 'More options',
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: onMenu,
          itemBuilder: (_) => [
            if (!chat.isGroup)
              const PopupMenuItem(
                value: ConversationMenu.profile,
                child: Text('View profile'),
              ),
            PopupMenuItem(
              value: ConversationMenu.mute,
              child: Text(chat.isMuted ? 'Unmute' : 'Mute'),
            ),
            const PopupMenuItem(
              value: ConversationMenu.wallpaper,
              child: Text('Chat wallpaper'),
            ),
            const PopupMenuItem(
              value: ConversationMenu.clear,
              child: Text('Clear chat'),
            ),
          ],
        ),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(),
      ),
    );
  }
}
