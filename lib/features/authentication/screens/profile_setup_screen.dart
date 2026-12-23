import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/image_rules.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/components/avatar_editor.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/form_message.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/sign_out_provider.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/submit_state.dart';

/// First setup step: photo, name and about. The username step saves it all.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen>
    with SubmitState {
  final _name = TextEditingController();
  final _about = TextEditingController();
  Uint8List? _photo;
  bool _isPhotoMissing = false;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  void _pick(Uint8List bytes) {
    try {
      ImageRules.requireAvatar(bytes);
      setState(() {
        _photo = bytes;
        _isPhotoMissing = false;
      });
    } on AppException catch (error) {
      AppFeedback.show(context, error.message);
    }
  }

  Future<void> _continue() async {
    final hasPhoto =
        _photo != null || ref.read(profileDraftProvider)?.avatarPath != null;
    setState(() => _isPhotoMissing = !hasPhoto);
    if (!hasPhoto) {
      setState(() => hasTried = true);
      formKey.currentState?.validate();
      return;
    }
    final photo = _photo;
    final saved = await submit(
      () => ref
          .read(profileDraftProvider.notifier)
          .save(name: _name.text.trim(), bio: _about.text.trim(), photo: photo),
    );
    if (!saved || !mounted) return;
    // Uploaded once. Coming back from the next step must not upload it again.
    _uploaded = photo ?? _uploaded;
    _photo = null;
    await context.push(AppRoutes.usernameSetup);
  }

  Uint8List? _uploaded;

  @override
  Widget build(BuildContext context) => AuthScaffold(
    title: 'Set up your profile',
    message: 'This is what friends see when they find you.',
    children: [
      Center(
        child: AvatarEditor(
          bytes: _photo ?? _uploaded,
          isBusy: isSubmitting,
          onPicked: _pick,
        ),
      ),
      if (_isPhotoMissing)
        const FormMessage('Add a profile picture', isCentered: true),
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
              autofillHints: const [AutofillHints.name],
              decoration: const InputDecoration(labelText: 'Full name'),
            ),
            TextFormField(
              controller: _about,
              validator: Validators.requiredAbout,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'About you'),
            ),
          ],
        ),
      ),
      FormMessage(submitError?.message),
      const SizedBox(height: AppSpace.lg),
      AppButton(
        label: 'Continue',
        isLoading: isSubmitting,
        onPressed: _continue,
      ),
      const SizedBox(height: 6),
      TextButton(
        onPressed: isSubmitting ? null : ref.read(signOutProvider),
        child: const Text('Use a different account'),
      ),
    ],
  );
}
