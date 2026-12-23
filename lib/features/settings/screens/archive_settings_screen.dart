import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/components/settings_group.dart';
import '../../chats/controllers/chats_controller.dart';
import '../controllers/settings_controller.dart';
import '../widgets/settings_page.dart';

class ArchiveSettingsScreen extends ConsumerWidget {
  const ArchiveSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = ref.watch(chatRowsProvider(true)).length;
    return SettingsPage(
      title: 'Archive settings',
      children: [
        SettingsGroup(
          children: [
            SettingsSwitch(
              icon: Icons.archive_outlined,
              title: 'Keep chats archived',
              subtitle: 'Archived chats stay hidden when a message arrives',
              value: ref.watch(settingsProvider.select((s) => s.keepArchived)),
              onChanged: (v) => ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(keepArchived: v)),
            ),
            SettingsTile(
              icon: Icons.inventory_2_outlined,
              title: 'Archived chats',
              subtitle: archived == 1 ? '1 chat' : '$archived chats',
              onTap: () => context.push(AppRoutes.archived),
            ),
            if (archived > 0)
              SettingsTile(
                icon: Icons.unarchive_outlined,
                title: 'Unarchive all',
                onTap: () {
                  ref
                      .read(chatsProvider.notifier)
                      .setAllArchived(archived: false);
                  AppFeedback.show(context, 'All chats are back in your list.');
                },
              ),
          ],
        ),
      ],
    );
  }
}
