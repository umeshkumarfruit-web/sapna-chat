import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../shared/components/settings_group.dart';
import '../widgets/settings_page.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const List<(String, String)> _faq = [
    (
      'How do I reply to one message?',
      'Swipe the message to the right, or press and hold it and choose Reply. '
          'On a computer, right-click the message.',
    ),
    (
      'How do I pin or archive a chat?',
      'Press and hold the chat in your list, then choose Pin to top or '
          'Archive.',
    ),
    (
      'Why does nobody answer?',
      'Your account and contacts are real, but chats, stories and calls still '
          'show sample data. They connect to other people in later phases.',
    ),
    (
      'How do I add a friend?',
      'Open Contacts, choose Find people and search for their username, name '
          'or mobile number. A number works only if its owner allows it under '
          'Settings, Privacy.',
    ),
    (
      'What happens when I block someone?',
      'They cannot find you, see your profile or send you requests, and any '
          'friendship ends. They are not told.',
    ),
    (
      'Where did my changes go?',
      'Your profile, photo and settings are saved to your account. Changes in '
          'sample chats and stories disappear when you restart.',
    ),
  ];

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: 'Help and support',
    children: [
      SettingsGroup(
        title: 'Common questions',
        children: [
          for (final (question, answer) in _faq)
            ExpansionTile(
              shape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 18),
              childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Text(question, style: context.text.titleMedium),
              children: [Text(answer)],
            ),
        ],
      ),
      SettingsGroup(
        title: 'Contact us',
        children: [
          SettingsTile(
            icon: Icons.mail_outline_rounded,
            title: AppConfig.supportEmail,
            subtitle: 'Placeholder address, tap to copy',
            trailing: const Icon(Icons.copy_rounded, size: 20),
            onTap: () async {
              await Clipboard.setData(
                const ClipboardData(text: AppConfig.supportEmail),
              );
              if (context.mounted) AppFeedback.show(context, 'Address copied.');
            },
          ),
        ],
      ),
    ],
  );
}
