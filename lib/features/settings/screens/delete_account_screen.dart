import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/preview_note.dart';
import '../providers/user_settings_provider.dart';
import '../widgets/settings_page.dart';

/// Asks for the account to be deleted. Deleting itself is a server job, so the
/// screen promises a request and nothing more.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  static const String _word = 'DELETE';
  final _confirm = TextEditingController();
  bool _isBusy = false;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _isBusy = true);
    var message = done;
    try {
      await action();
      _confirm.clear();
    } on AppException catch (error) {
      message = error.message;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    AppFeedback.show(context, message);
  }

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: 'Delete account',
    children: [
      const SizedBox(height: 12),
      AsyncView(
        value: ref.watch(deletionRequestProvider),
        errorMessage: 'We could not check for an earlier request.',
        onRetry: () => ref.invalidate(deletionRequestProvider),
        builder: (isRequested) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: isRequested ? _requested() : _ask(),
        ),
      ),
    ],
  );

  List<Widget> _requested() => [
    Text('Deletion requested', style: context.text.headlineSmall),
    const SizedBox(height: 8),
    Text(
      'We have your request. Your account keeps working until it is deleted. '
      'You can still change your mind.',
      style: context.text.bodyLarge,
    ),
    const SizedBox(height: 20),
    AppButton(
      label: 'Keep my account',
      isLoading: _isBusy,
      onPressed: () => _run(
        ref.read(deletionRequestProvider.notifier).cancel,
        'Request cancelled. Your account stays.',
      ),
    ),
  ];

  List<Widget> _ask() => [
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
      'This sends a request. Until our team has processed it, you can cancel '
      'here.',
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
        onPressed: value.text.trim() == _word && !_isBusy
            ? () => _run(
                ref.read(deletionRequestProvider.notifier).request,
                'Your request was sent.',
              )
            : null,
        child: Text(_isBusy ? 'Sending…' : 'Request deletion'),
      ),
    ),
  ];
}
