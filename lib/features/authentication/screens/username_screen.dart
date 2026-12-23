import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/preview_note.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/submit_state.dart';

class UsernameScreen extends ConsumerStatefulWidget {
  const UsernameScreen({super.key});

  @override
  ConsumerState<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends ConsumerState<UsernameScreen>
    with SubmitState {
  final _username = TextEditingController();

  Set<String> get _taken => {
    for (final user in ref.read(usersProvider).values) user.username,
  };

  List<String> get _suggestions {
    final parts = ref
        .read(currentUserProvider)
        .name
        .toLowerCase()
        .replaceAll(RegExp('[^a-z ]'), '')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return const [];
    final joined = parts.join('.');
    return {
      joined,
      '${parts.first}_${DateTime.now().year}',
      'hey.${parts.first}',
    }.where((s) => Validators.username(s, taken: _taken) == null).toList();
  }

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  void _finish() => submit(() {
    final user = ref.read(currentUserProvider);
    ref
        .read(currentUserProvider.notifier)
        .update(user.copyWith(username: _username.text.trim()));
    context.go(AppRoutes.chats);
  });

  @override
  Widget build(BuildContext context) => AuthScaffold(
    title: 'Choose a username',
    message: 'People can find you by it without knowing your number.',
    children: [
      Form(
        key: formKey,
        autovalidateMode: validateMode,
        child: TextFormField(
          controller: _username,
          autofocus: true,
          autocorrect: false,
          validator: (v) => Validators.username(v, taken: _taken),
          inputFormatters: [
            TextInputFormatter.withFunction(
              (_, next) => next.copyWith(text: next.text.toLowerCase()),
            ),
            LengthLimitingTextInputFormatter(20),
          ],
          onFieldSubmitted: (_) => _finish(),
          decoration: const InputDecoration(
            labelText: 'Username',
            prefixIcon: Icon(Icons.alternate_email_rounded),
          ),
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
      const SizedBox(height: AppSpace.lg),
      const PreviewNote(
        'Preview: this checks the sample contacts only. Real availability '
        'needs the backend.',
      ),
      const SizedBox(height: AppSpace.xl),
      AppButton(
        label: 'Start chatting',
        isLoading: isSubmitting,
        onPressed: _finish,
      ),
    ],
  );
}
