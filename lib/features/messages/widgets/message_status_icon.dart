import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/message_model.dart';

/// A clock: on its way. One tick: sent. Two grey ticks: delivered. Two orange ticks: read.
class MessageStatusIcon extends StatelessWidget {
  const MessageStatusIcon(this.status, {super.key});

  final MessageStatus status;

  @override
  Widget build(BuildContext context) => Icon(
    switch (status) {
      MessageStatus.sending => Icons.schedule_rounded,
      MessageStatus.failed => Icons.error_outline_rounded,
      MessageStatus.sent => Icons.done_rounded,
      MessageStatus.delivered || MessageStatus.read => Icons.done_all_rounded,
    },
    size: 16,
    color: switch (status) {
      MessageStatus.failed => context.colors.error,
      MessageStatus.read => context.palette.accentText,
      _ => context.palette.textSecondary,
    },
    semanticLabel: switch (status) {
      MessageStatus.sending => 'Sending',
      MessageStatus.failed => 'Not sent',
      MessageStatus.sent => 'Sent',
      MessageStatus.delivered => 'Delivered',
      MessageStatus.read => 'Read',
    },
  );
}
