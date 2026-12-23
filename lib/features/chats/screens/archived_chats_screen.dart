import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/state_views.dart';
import '../controllers/chats_controller.dart';
import '../widgets/chat_tile.dart';

class ArchivedChatsScreen extends ConsumerWidget {
  const ArchivedChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(chatRowsProvider(true));
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Archived chats'),
      ),
      body: rows.isEmpty
          ? const EmptyState(
              title: 'Nothing archived',
              message: 'Long-press a chat and choose Archive to move it here.',
            )
          : CenteredPage(
              child: ListView(
                children: [for (final chat in rows) ChatTile(chat: chat)],
              ),
            ),
    );
  }
}
