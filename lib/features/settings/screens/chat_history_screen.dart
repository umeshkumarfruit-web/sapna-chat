import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../shared/components/settings_group.dart';
import '../../chats/controllers/chats_controller.dart';
import '../widgets/settings_page.dart';

class ChatHistoryScreen extends ConsumerWidget {
  const ChatHistoryScreen({super.key});

  Future<void> _run(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
    required String done,
    required Future<void> Function() onConfirm,
  }) async {
    final ok = await AppFeedback.confirm(
      context,
      title: title,
      message: message,
      action: action,
      destructive: true,
    );
    if (!ok) return;
    var result = done;
    try {
      await onConfirm();
    } on AppException catch (error) {
      result = error.message;
    }
    if (context.mounted) AppFeedback.show(context, result);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.read(chatsProvider.notifier);
    return SettingsPage(
      title: 'Chat history',
      children: [
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.ios_share_rounded,
              title: 'Export chat',
              onTap: () => AppFeedback.comingLater(context, 'Exporting chats'),
            ),
            SettingsTile(
              icon: Icons.cloud_upload_outlined,
              title: 'Back up chats',
              onTap: () => AppFeedback.comingLater(context, 'Chat backup'),
            ),
            SettingsTile(
              icon: Icons.archive_outlined,
              title: 'Archive all chats',
              onTap: () => _run(
                context,
                title: 'Archive every chat?',
                message: 'You can bring them back from Archive settings.',
                action: 'Archive all',
                done: 'All chats archived.',
                onConfirm: () => chats.archiveAll(archived: true),
              ),
            ),
          ],
        ),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.delete_sweep_outlined,
              title: 'Clear all messages',
              isDestructive: true,
              onTap: () => _run(
                context,
                title: 'Clear every message?',
                message:
                    'Your chats stay in the list with no messages in them. The '
                    'other people keep theirs.',
                action: 'Clear all',
                done: 'All messages cleared.',
                onConfirm: chats.clearAll,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
