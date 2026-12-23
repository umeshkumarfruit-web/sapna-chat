import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/state_views.dart';
import '../controllers/settings_controller.dart';
import '../widgets/settings_page.dart';

class BlockedContactsScreen extends ConsumerWidget {
  const BlockedContactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(settingsProvider.select((s) => s.blockedIds));
    final users = ref.watch(usersProvider);
    final blocked = ids.map((id) => users[id]).nonNulls.toList();
    if (blocked.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.settingsPrivacy),
          title: const Text('Blocked contacts'),
        ),
        body: const EmptyState(
          title: 'Nobody is blocked',
          message: 'You can block someone from their profile.',
        ),
      );
    }
    return SettingsPage(
      title: 'Blocked contacts',
      fallback: AppRoutes.settingsPrivacy,
      children: [
        SettingsGroup(
          children: [
            for (final user in blocked)
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                leading: AppAvatar.user(user, size: 44, showStatus: false),
                title: Text(user.name),
                subtitle: Text('@${user.username}'),
                trailing: TextButton(
                  onPressed: () => ref
                      .read(settingsProvider.notifier)
                      .toggleBlocked(user.id),
                  child: const Text('Unblock'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
