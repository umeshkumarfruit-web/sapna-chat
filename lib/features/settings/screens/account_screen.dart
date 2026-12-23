import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/settings_group.dart';
import '../widgets/settings_page.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return SettingsPage(
      title: 'Account information',
      children: [
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.person_outline_rounded,
              title: user.name,
              subtitle: 'Display name',
              onTap: () => context.push(AppRoutes.profileEdit),
            ),
            SettingsTile(
              icon: Icons.alternate_email_rounded,
              title: user.username,
              subtitle: 'Username',
              onTap: () => context.push(AppRoutes.profileEdit),
            ),
            SettingsTile(
              icon: Icons.phone_outlined,
              title: user.phone,
              subtitle: 'Mobile number',
              onTap: () =>
                  AppFeedback.comingLater(context, 'Changing your number'),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Security',
          children: [
            SettingsTile(
              icon: Icons.lock_outline_rounded,
              title: 'Change password',
              onTap: () =>
                  AppFeedback.comingLater(context, 'Changing your password'),
            ),
            SettingsTile(
              icon: Icons.devices_rounded,
              title: 'Signed-in devices',
              subtitle: 'Only this device in the preview',
              onTap: () =>
                  AppFeedback.comingLater(context, 'Device management'),
            ),
          ],
        ),
      ],
    );
  }
}
