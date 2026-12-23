import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../models/user_settings_model.dart';
import '../../../shared/components/choice_sheet.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/preview_note.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../blocked_users/providers/blocked_users_provider.dart';
import '../providers/user_settings_provider.dart';
import '../widgets/save_setting.dart';
import '../widgets/settings_page.dart';

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required Audience selected,
    required UserSettingsModel Function(UserSettingsModel, Audience) apply,
  }) async {
    final choice = await showChoiceSheet<Audience>(
      context,
      title: title,
      options: Audience.values,
      selected: selected,
      label: (audience) => audience.label,
    );
    if (choice != null && context.mounted) {
      await saveSetting(context, ref, (s) => apply(s, choice));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPage(
    title: 'Privacy',
    children: [
      AsyncView(
        value: ref.watch(userSettingsProvider),
        errorMessage: 'Your settings could not be loaded.',
        onRetry: () => ref.invalidate(userSettingsProvider),
        builder: (settings) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _groups(context, ref, settings),
        ),
      ),
    ],
  );

  List<Widget> _groups(
    BuildContext context,
    WidgetRef ref,
    UserSettingsModel settings,
  ) {
    final blocked = ref.watch(blockedUsersProvider).value;
    return [
      SettingsGroup(
        title: 'Who can see',
        children: [
          SettingsTile(
            icon: Icons.schedule_rounded,
            title: 'Last seen',
            subtitle: settings.lastSeen.label,
            onTap: () => _choose(
              context,
              ref,
              title: 'Who can see your last seen',
              selected: settings.lastSeen,
              apply: (s, choice) => s.copyWith(lastSeen: choice),
            ),
          ),
          SettingsTile(
            icon: Icons.account_circle_outlined,
            title: 'Profile photo',
            subtitle: settings.photo.label,
            onTap: () => _choose(
              context,
              ref,
              title: 'Who can see your profile photo',
              selected: settings.photo,
              apply: (s, choice) => s.copyWith(photo: choice),
            ),
          ),
        ],
      ),
      SettingsGroup(
        title: 'Messages',
        children: [
          SettingsSwitch(
            icon: Icons.done_all_rounded,
            title: 'Read receipts',
            subtitle: 'If off, you will not see them from others either',
            value: settings.readReceipts,
            onChanged: (value) => saveSetting(
              context,
              ref,
              (s) => s.copyWith(readReceipts: value),
            ),
          ),
          SettingsTile(
            icon: Icons.block_rounded,
            title: 'Blocked contacts',
            subtitle: switch (blocked?.length) {
              null => null,
              0 => 'None',
              final count => '$count blocked',
            },
            onTap: () => context.push(AppRoutes.settingsBlocked),
          ),
        ],
      ),
      SettingsGroup(
        title: 'Finding you',
        children: [
          if (ref.watch(authProvider).user?.phone.isNotEmpty ?? false)
            SettingsSwitch(
              icon: Icons.person_search_rounded,
              title: 'Find me by mobile number',
              subtitle:
                  'For people who know your whole number. It is not shown.',
              value: settings.phoneDiscoverable,
              onChanged: (value) => saveSetting(
                context,
                ref,
                (s) => s.copyWith(phoneDiscoverable: value),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      const PreviewNote(
        '"My contacts" means the people you are friends with. People you '
        'block see neither your photo nor your last seen.',
      ),
    ];
  }
}
