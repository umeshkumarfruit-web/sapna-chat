import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/form_message.dart';
import '../../profile/providers/profile_provider.dart';
import '../../profile/widgets/username_field.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/submit_state.dart';

/// Second setup step. Saving here completes the profile, and the router then
/// opens the chats.
class UsernameScreen extends ConsumerStatefulWidget {
  const UsernameScreen({super.key});

  @override
  ConsumerState<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends ConsumerState<UsernameScreen>
    with SubmitState {
  final _username = TextEditingController();

  /// Ideas from the name. Tapping one checks it like any typed name.
  List<String> get _suggestions {
    final parts = (ref.read(profileDraftProvider)?.name ?? '')
        .toLowerCase()
        .replaceAll(RegExp('[^a-z ]'), '')
        .split(' ')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return const [];
    return {
      parts.join('_'),
      '${parts.first}_${DateTime.now().year}',
      'hey_${parts.first}',
    }.where((name) => Validators.username(name) == null).toList();
  }

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  void _finish() {
    final draft = ref.read(profileDraftProvider);
    if (draft == null) return;
    submit(
      () => ref
          .read(profileProvider.notifier)
          .complete(
            name: draft.name,
            username: _username.text.trim(),
            bio: draft.bio,
            avatarPath: draft.avatarPath,
          ),
    );
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    title: 'Choose a username',
    message: 'People can find you by it without knowing your contact details.',
    children: [
      Form(
        key: formKey,
        autovalidateMode: validateMode,
        child: UsernameField(
          controller: _username,
          autofocus: true,
          onChanged: clearError,
          onSubmitted: _finish,
        ),
      ),
      const SizedBox(height: AppSpace.md),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final name in _suggestions)
            ActionChip(
              label: Text('@$name'),
              onPressed: () => _username.value = TextEditingValue(
                text: name,
                selection: TextSelection.collapsed(offset: name.length),
              ),
            ),
        ],
      ),
      FormMessage(submitError?.message),
      const SizedBox(height: AppSpace.xl),
      AppButton(
        label: 'Start chatting',
        isLoading: isSubmitting,
        onPressed: _finish,
      ),
    ],
  );
}
