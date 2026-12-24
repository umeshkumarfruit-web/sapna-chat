import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../models/message_model.dart';
import '../../chats/controllers/chats_controller.dart';
import '../../settings/providers/user_settings_provider.dart';
import '../data/message_repository.dart';
import 'message_status_icon.dart';

/// Loads again when the other person receives or reads something.
final _receiptProvider = FutureProvider.autoDispose
    .family<MessageReceipt, MessageModel>((ref, message) {
      ref.watch(
        chatProvider(message.conversationId)
            .select((chat) => (chat?.peerDeliveredSeq, chat?.peerReadSeq)),
      );
      return ref.watch(messageRepositoryProvider).receipt(message.id);
    }, retry: (_, _) => null);

/// When a message of mine was sent, arrived and was seen.
Future<void> showMessageInfo(BuildContext context, MessageModel message) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _MessageInfo(message),
    );

class _MessageInfo extends ConsumerWidget {
  const _MessageInfo(this.message);

  final MessageModel message;

  static String _label(DateTime time) =>
      '${DateLabels.day(time)}, ${DateLabels.time(time)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answer = ref.watch(_receiptProvider(message));
    final receipt = answer.value;
    final sharesReads =
        ref.watch(userSettingsProvider).value?.readReceipts ?? true;
    // The last known times stay while newer ones load.
    String text(DateTime? time, String none) => time != null
        ? _label(time)
        : receipt != null
        ? none
        : answer.hasError
        ? AppException.from(answer.error!).message
        : 'Loading…';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Message info', style: context.text.titleLarge),
            ),
            _Row(
              MessageStatus.read,
              'Seen',
              text(
                receipt?.readAt,
                sharesReads
                    ? 'Not seen yet'
                    : 'Turn on read receipts in Settings to see this',
              ),
            ),
            _Row(
              MessageStatus.delivered,
              'Delivered',
              text(receipt?.deliveredAt, 'Not delivered yet'),
            ),
            _Row(MessageStatus.sent, 'Sent', _label(message.sentAt)),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.status, this.title, this.time);

  final MessageStatus status;
  final String title;
  final String time;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    leading: ExcludeSemantics(child: MessageStatusIcon(status)),
    title: Text(title),
    subtitle: Text(time),
  );
}
