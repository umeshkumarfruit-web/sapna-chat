import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../authentication/providers/sign_out_provider.dart';
import '../controllers/settings_controller.dart';
import '../widgets/settings_page.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Log out?',
      message: 'You need a new code to log in again on this device.',
      action: 'Log out',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(signOutProvider)();
    } on AppException catch (error) {
      if (context.mounted) AppFeedback.show(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final settings = ref.watch(settingsProvider);
    final mode = ref.watch(themeModeProvider);
    SettingsTile link(
      IconData icon,
      String title,
      String route, [
      String? subtitle,
    ]) => SettingsTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: () => context.push(route),
    );

    return SettingsPage(
      title: 'Settings',
      fallback: AppRoutes.chats,
      children: [
        SettingsGroup(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              leading: AppAvatar.user(user, size: 56, showStatus: false),
              title: Text(user.name),
              subtitle: Text('@${user.username}'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.profile),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Account',
          children: [
            link(Icons.edit_outlined, 'Edit profile', AppRoutes.profileEdit),
            link(
              Icons.badge_outlined,
              'Account information',
              AppRoutes.settingsAccount,
            ),
            link(
              Icons.shield_outlined,
              'Privacy',
              AppRoutes.settingsPrivacy,
              'Last seen, photo, read receipts, blocked',
            ),
          ],
        ),
        SettingsGroup(
          title: 'Chats',
          children: [
            link(
              Icons.wallpaper_rounded,
              'Chat wallpaper',
              AppRoutes.settingsWallpaper,
              settings.wallpaper.label,
            ),
            link(
              Icons.history_rounded,
              'Chat history',
              AppRoutes.settingsHistory,
            ),
            link(
              Icons.archive_outlined,
              'Archive settings',
              AppRoutes.settingsArchive,
            ),
          ],
        ),
        SettingsGroup(
          title: 'Notifications',
          children: [
            link(
              Icons.notifications_none_rounded,
              'Notifications and sounds',
              AppRoutes.settingsNotifications,
              'Messages, groups, calls',
            ),
          ],
        ),
        SettingsGroup(
          title: 'Appearance',
          children: [
            SettingsSwitch(
              icon: Icons.dark_mode_outlined,
              title: 'Dark mode',
              value: context.theme.brightness == Brightness.dark,
              onChanged: (on) => ref
                  .read(themeModeProvider.notifier)
                  .set(on ? ThemeMode.dark : ThemeMode.light),
            ),
            link(
              Icons.palette_outlined,
              'Theme settings',
              AppRoutes.settingsAppearance,
              switch (mode) {
                ThemeMode.light => 'Light',
                ThemeMode.dark => 'Dark',
                ThemeMode.system => 'Same as device',
              },
            ),
          ],
        ),
        SettingsGroup(
          title: 'More',
          children: [
            link(
              Icons.help_outline_rounded,
              'Help and support',
              AppRoutes.settingsHelp,
            ),
            link(
              Icons.info_outline_rounded,
              'About ${AppConfig.appName}',
              AppRoutes.settingsAbout,
              'Version ${AppConfig.version}',
            ),
          ],
        ),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.logout_rounded,
              title: 'Log out',
              isDestructive: true,
              onTap: () => _logout(context, ref),
            ),
            SettingsTile(
              icon: Icons.delete_forever_outlined,
              title: 'Delete account',
              isDestructive: true,
              onTap: () => context.push(AppRoutes.settingsDelete),
            ),
          ],
        ),
      ],
    );
  }
}
