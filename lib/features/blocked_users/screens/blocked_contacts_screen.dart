import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../models/contact_model.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/state_views.dart';
import '../../contacts/widgets/contact_actions.dart';
import '../providers/blocked_users_provider.dart';

class BlockedContactsScreen extends ConsumerWidget {
  const BlockedContactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      leading: const AppBackButton(fallback: AppRoutes.settingsPrivacy),
      title: const Text('Blocked contacts'),
    ),
    body: CenteredPage(
      child: AsyncView(
        value: ref.watch(blockedUsersProvider),
        errorMessage: 'Your blocked contacts could not be loaded.',
        onRetry: () => ref.invalidate(blockedUsersProvider),
        builder: (blocked) => blocked.isEmpty
            ? const EmptyState(
                title: 'Nobody is blocked',
                message: 'You can block someone from their profile.',
              )
            : _List(blocked: blocked),
      ),
    ),
  );
}

class _List extends StatelessWidget {
  const _List({required this.blocked});

  final List<ContactModel> blocked;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
    children: [
      SettingsGroup(
        children: [
          for (final contact in blocked)
            ListTile(
              key: ValueKey(contact.user.id),
              contentPadding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
              leading: AppAvatar.user(
                contact.user,
                size: 44,
                showStatus: false,
              ),
              title: Text(
                contact.user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '@${contact.user.username}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: ContactActions(contact: contact),
            ),
        ],
      ),
    ],
  );
}
