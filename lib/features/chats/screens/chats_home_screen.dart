import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/state_views.dart';
import '../widgets/chat_list_pane.dart';

/// Root of the Chats section: the list on phones, a prompt beside it on wide
/// screens.
class ChatsHomeScreen extends StatelessWidget {
  const ChatsHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => context.isCompact
      ? const Scaffold(body: ChatListPane())
      : Scaffold(
          backgroundColor: context.palette.chatBackground,
          body: const EmptyState(
            title: 'Pick a conversation',
            message: 'Choose a chat from the list to read and reply here.',
          ),
        );
}
