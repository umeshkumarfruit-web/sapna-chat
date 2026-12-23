import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/avatar_editor.dart';
import '../../../shared/widgets/app_button.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/submit_state.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen>
    with SubmitState {
  late final _name = TextEditingController(
    text: ref.read(currentUserProvider).name,
  );
  late final _about = TextEditingController(
    text: ref.read(currentUserProvider).about,
  );

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  void _save() => submit(() {
    final user = ref.read(currentUserProvider);
    ref
        .read(currentUserProvider.notifier)
        .update(
          user.copyWith(name: _name.text.trim(), about: _about.text.trim()),
        );
    context.push(AppRoutes.usernameSetup);
  });

  @override
  Widget build(BuildContext context) => AuthScaffold(
    title: 'Set up your profile',
    message: 'This is what friends see when they find you.',
    children: [
      const Center(child: AvatarEditor()),
      const SizedBox(height: AppSpace.xl),
      Form(
        key: formKey,
        autovalidateMode: validateMode,
        child: Column(
          spacing: 14,
          children: [
            TextFormField(
              controller: _name,
              validator: Validators.name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Display name'),
            ),
            TextFormField(
              controller: _about,
              validator: Validators.about,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'About (optional)'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      AppButton(label: 'Continue', isLoading: isSubmitting, onPressed: _save),
    ],
  );
}
