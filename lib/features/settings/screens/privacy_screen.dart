import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../shared/components/choice_sheet.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/preview_note.dart';
import '../controllers/settings_controller.dart';
import '../widgets/settings_page.dart';

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  Future<void> _choose(
    BuildContext context,
    String title,
    Audience selected,
    ValueChanged<Audience> onChosen,
  ) async {
    final choice = await showChoiceSheet<Audience>(
      context,
      title: title,
      options: Audience.values,
      selected: selected,
      label: (a) => a.label,
    );
    if (choice != null) onChosen(choice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return SettingsPage(
      title: 'Privacy',
      children: [
        SettingsGroup(
          title: 'Who can see',
          children: [
            SettingsTile(
              icon: Icons.schedule_rounded,
              title: 'Last seen',
              subtitle: settings.lastSeen.label,
              onTap: () => _choose(
                context,
                'Who can see your last seen',
                settings.lastSeen,
                (v) => controller.update((s) => s.copyWith(lastSeen: v)),
              ),
            ),
            SettingsTile(
              icon: Icons.account_circle_outlined,
              title: 'Profile photo',
              subtitle: settings.photo.label,
              onTap: () => _choose(
                context,
                'Who can see your profile photo',
                settings.photo,
                (v) => controller.update((s) => s.copyWith(photo: v)),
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
              onChanged: (v) =>
                  controller.update((s) => s.copyWith(readReceipts: v)),
            ),
            SettingsTile(
              icon: Icons.block_rounded,
              title: 'Blocked contacts',
              subtitle: settings.blockedIds.isEmpty
                  ? 'None'
                  : '${settings.blockedIds.length} blocked',
              onTap: () => context.push(AppRoutes.settingsBlocked),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const PreviewNote(
          'Preview: these choices are not enforced until the backend exists.',
        ),
      ],
    );
  }
}
