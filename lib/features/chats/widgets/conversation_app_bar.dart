import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/call_model.dart';
import '../../../models/chat_model.dart';
import '../../calls/widgets/start_call.dart';
import '../../contacts/widgets/live_presence.dart';
import '../../messages/controllers/typing_controller.dart';

enum ConversationMenu { profile, search, mute, wallpaper, clear }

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTyping = ref.watch(typingProvider(chat.id));
    final small = context.text.labelSmall?.copyWith(fontSize: 12.5);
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
        onTap: () => context.push(AppRoutes.user(chat.peer.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Row(
            spacing: 11,
            children: [
              ContactAvatar(contact: chat.contact, size: 42),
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
                    if (isTyping)
                      Text(
                        'Typing…',
                        style: small?.copyWith(
                          color: context.palette.accentText,
                        ),
                      )
                    else
                      PresenceText(
                        contact: chat.contact,
                        showLastSeen: true,
                        style: small,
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
          onPressed: chat.canWrite
              ? () => startCall(context, ref, chat.peer, CallType.audio)
              : null,
        ),
        IconButton(
          tooltip: 'Video call',
          icon: const Icon(Icons.videocam_outlined, size: 27),
          onPressed: chat.canWrite
              ? () => startCall(context, ref, chat.peer, CallType.video)
              : null,
        ),
        PopupMenuButton<ConversationMenu>(
          tooltip: 'More options',
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: onMenu,
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: ConversationMenu.profile,
              child: Text('View profile'),
            ),
            const PopupMenuItem(
              value: ConversationMenu.search,
              child: Text('Search'),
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

/// Replaces the header while messages are being chosen.
class SelectionAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SelectionAppBar({
    required this.count,
    required this.onClose,
    required this.onDelete,
    this.onCopy,
    this.onForward,
    super.key,
  });

  final int count;
  final VoidCallback onClose;
  final VoidCallback onDelete;
  final VoidCallback? onCopy;
  final VoidCallback? onForward;

  @override
  Size get preferredSize => const Size.fromHeight(65);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 64,
    leading: IconButton(
      tooltip: 'Stop selecting',
      icon: const Icon(Icons.close_rounded),
      onPressed: onClose,
    ),
    title: Text('$count selected'),
    actions: [
      if (onCopy != null)
        IconButton(
          tooltip: 'Copy',
          icon: const Icon(Icons.copy_rounded),
          onPressed: onCopy,
        ),
      if (onForward != null)
        IconButton(
          tooltip: 'Forward',
          icon: const Icon(Icons.forward_rounded),
          onPressed: onForward,
        ),
      IconButton(
        tooltip: 'Delete for me',
        icon: const Icon(Icons.delete_outline_rounded),
        onPressed: onDelete,
      ),
    ],
  );
}
