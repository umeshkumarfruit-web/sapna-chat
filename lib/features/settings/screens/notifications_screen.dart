import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/components/choice_sheet.dart';
import '../../../shared/components/settings_group.dart';
import '../../../shared/widgets/preview_note.dart';
import '../controllers/settings_controller.dart';
import '../widgets/settings_page.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return SettingsPage(
      title: 'Notifications',
      children: [
        SettingsGroup(
          title: 'Notify me about',
          children: [
            SettingsSwitch(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Messages',
              value: settings.messageAlerts,
              onChanged: (v) =>
                  controller.update((s) => s.copyWith(messageAlerts: v)),
            ),
            SettingsSwitch(
              icon: Icons.groups_outlined,
              title: 'Groups',
              value: settings.groupAlerts,
              onChanged: (v) =>
                  controller.update((s) => s.copyWith(groupAlerts: v)),
            ),
            SettingsSwitch(
              icon: Icons.call_outlined,
              title: 'Calls',
              value: settings.callAlerts,
              onChanged: (v) =>
                  controller.update((s) => s.copyWith(callAlerts: v)),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Sound',
          children: [
            SettingsTile(
              icon: Icons.music_note_outlined,
              title: 'Alert sound',
              subtitle: settings.sound.label,
              onTap: () async {
                final sound = await showChoiceSheet<AlertSound>(
                  context,
                  title: 'Alert sound',
                  options: AlertSound.values,
                  selected: settings.sound,
                  label: (s) => s.label,
                );
                if (sound != null) {
                  controller.update((s) => s.copyWith(sound: sound));
                }
              },
            ),
            SettingsSwitch(
              icon: Icons.vibration_rounded,
              title: 'Vibrate',
              value: settings.vibrate,
              onChanged: (v) =>
                  controller.update((s) => s.copyWith(vibrate: v)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const PreviewNote(
          'Preview: no notifications or sounds are sent in this phase.',
        ),
      ],
    );
  }
}
