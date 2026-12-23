import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../shared/widgets/preview_note.dart';
import '../widgets/settings_page.dart';

/// Delete-account design. There is no account yet, so nothing is deleted.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  static const String _word = 'DELETE';
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: 'Delete account',
    children: [
      const SizedBox(height: 12),
      Text('This cannot be undone', style: context.text.headlineSmall),
      const SizedBox(height: 8),
      Text('Deleting your account will remove:', style: context.text.bodyLarge),
      const SizedBox(height: 8),
      for (final item in const [
        'Your profile, username and photo',
        'Your messages, stories and call history',
        'Your contacts and friend requests',
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            spacing: 10,
            children: [
              Icon(Icons.close_rounded, size: 20, color: context.colors.error),
              Expanded(child: Text(item, style: context.text.bodyLarge)),
            ],
          ),
        ),
      const SizedBox(height: 18),
      const PreviewNote(
        'Preview: there is no real account yet, so this button deletes nothing.',
      ),
      const SizedBox(height: 18),
      TextField(
        controller: _confirm,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(labelText: 'Type $_word to confirm'),
      ),
      const SizedBox(height: 14),
      ValueListenableBuilder(
        valueListenable: _confirm,
        builder: (_, value, _) => FilledButton(
          style: FilledButton.styleFrom(backgroundColor: context.colors.error),
          onPressed: value.text.trim() == _word
              ? () => AppFeedback.comingLater(context, 'Account deletion')
              : null,
          child: const Text('Delete account'),
        ),
      ),
    ],
  );
}
