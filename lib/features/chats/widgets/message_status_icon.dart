import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/message_model.dart';

/// One tick: sent. Two grey ticks: delivered. Two orange ticks: read.
class MessageStatusIcon extends StatelessWidget {
  const MessageStatusIcon(this.status, {super.key});

  final MessageStatus status;

  @override
  Widget build(BuildContext context) => Icon(
    status == MessageStatus.sent ? Icons.done_rounded : Icons.done_all_rounded,
    size: 16,
    color: status == MessageStatus.read
        ? context.palette.accentText
        : context.palette.textSecondary,
    semanticLabel: switch (status) {
      MessageStatus.sent => 'Sent',
      MessageStatus.delivered => 'Delivered',
      MessageStatus.read => 'Read',
    },
  );
}
