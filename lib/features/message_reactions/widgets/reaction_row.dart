import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../authentication/providers/auth_provider.dart';

/// Each emoji under a message, with a number when both people chose it.
class ReactionRow extends ConsumerWidget {
  const ReactionRow({required this.reactions, required this.onTap, super.key});

  final Map<String, String> reactions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = <String, int>{};
    for (final emoji in reactions.values) {
      counts[emoji] = (counts[emoji] ?? 0) + 1;
    }
    final mine = reactions[ref.watch(userIdProvider)];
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
              onTap: onTap,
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

/// Who reacted, and with what. Returns true to take my reaction back.
Future<bool?> showReactions(
  BuildContext context,
  ChatModel chat,
  MessageModel message,
) => showModalBottomSheet<bool>(
  context: context,
  useRootNavigator: true,
  builder: (_) => Consumer(
    builder: (context, ref, _) {
      final me = ref.watch(currentUserProvider);
      final myId = ref.watch(userIdProvider);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Reactions', style: context.text.titleLarge),
            ),
            for (final MapEntry(key: userId, value: emoji)
                in message.reactions.entries)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: AppAvatar(
                  image: userId == myId ? me.avatar : chat.peer.avatar,
                  size: 42,
                ),
                title: Text(userId == myId ? 'You' : chat.title),
                subtitle: userId == myId && chat.canWrite
                    ? const Text('Tap to remove')
                    : null,
                trailing: Text(emoji, style: const TextStyle(fontSize: 24)),
                onTap: userId == myId && chat.canWrite
                    ? () => Navigator.pop(context, true)
                    : null,
              ),
            const SizedBox(height: 12),
          ],
        ),
      );
    },
  ),
);
