import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/message_model.dart';
import '../../../shared/components/action_sheet.dart';
import '../../../shared/widgets/pressable.dart';

enum MessageAction {
  reply,
  forward,
  copy,
  edit,
  info,
  select,
  deleteForMe,
  deleteForEveryone,
  retry,
  discard,
}

sealed class MessageChoice {
  const MessageChoice();
}

class ActionChoice extends MessageChoice {
  const ActionChoice(this.action);
  final MessageAction action;
}

class ReactionChoice extends MessageChoice {
  const ReactionChoice(this.emoji);
  final String emoji;
}

const List<String> quickReactions = ['❤️', '👍', '😂', '😮', '😢', '🙏'];

/// Offers only what applies to [message].
Future<MessageChoice?> showMessageActions(
  BuildContext context,
  MessageModel message, {
  required String me,
  required bool canWrite,
}) {
  final isMine = message.senderId == me;
  final live = !message.isDeleted;
  SheetAction<MessageChoice> action(
    IconData icon,
    String label,
    MessageAction value, {
    bool destructive = false,
  }) => SheetAction(
    icon: icon,
    label: label,
    value: ActionChoice(value),
    isDestructive: destructive,
  );

  return showActionSheet<MessageChoice>(
    context,
    header: live && canWrite && message.isSaved
        ? _ReactionRow(selected: message.reactions[me])
        : null,
    actions: [
      if (message.hasFailed) ...[
        action(Icons.refresh_rounded, 'Send again', MessageAction.retry),
        action(
          Icons.delete_outline_rounded,
          'Discard',
          MessageAction.discard,
          destructive: true,
        ),
      ],
      if (live) ...[
        if (canWrite && message.isSaved)
          action(Icons.reply_rounded, 'Reply', MessageAction.reply),
        if (message.isSaved)
          action(Icons.forward_rounded, 'Forward', MessageAction.forward),
        if (message.text.isNotEmpty)
          action(Icons.copy_rounded, 'Copy', MessageAction.copy),
        if (isMine && canWrite && message.canEdit)
          action(Icons.edit_outlined, 'Edit', MessageAction.edit),
        if (isMine && message.isSaved)
          action(Icons.info_outline_rounded, 'Info', MessageAction.info),
      ],
      if (message.isSaved) ...[
        action(
          Icons.check_circle_outline_rounded,
          'Select',
          MessageAction.select,
        ),
        action(
          Icons.delete_outline_rounded,
          'Delete for me',
          MessageAction.deleteForMe,
          destructive: true,
        ),
        if (isMine && message.canDeleteForEveryone)
          action(
            Icons.delete_sweep_outlined,
            'Delete for everyone',
            MessageAction.deleteForEveryone,
            destructive: true,
          ),
      ],
    ],
  );
}

class _ReactionRow extends StatelessWidget {
  const _ReactionRow({this.selected});

  final String? selected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final emoji in quickReactions)
          Pressable(
            scale: 0.82,
            child: Material(
              color: emoji == selected
                  ? context.palette.tint
                  : context.palette.field,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.pop<MessageChoice>(
                  context,
                  ReactionChoice(emoji),
                ),
                child: Semantics(
                  button: true,
                  label: 'React with $emoji',
                  excludeSemantics: true,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: Text(emoji, style: const TextStyle(fontSize: 23)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
