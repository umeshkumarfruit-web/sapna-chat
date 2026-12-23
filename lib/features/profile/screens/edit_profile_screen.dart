import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../providers/app_providers.dart';

import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/form_message.dart';
import '../../authentication/widgets/submit_state.dart';
import '../providers/profile_provider.dart';
import '../widgets/my_avatar_editor.dart';
import '../widgets/username_field.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen>
    with SubmitState {
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _about;
  late final String _original;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _original = user.username;
    _name = TextEditingController(text: user.name);
    _username = TextEditingController(text: user.username);
    _about = TextEditingController(text: user.about);
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await submit(
      () => ref
          .read(profileProvider.notifier)
          .save(
            name: _name.text.trim(),
            username: _username.text.trim(),
            bio: _about.text.trim(),
          ),
    );
    if (!saved || !mounted) return;
    AppFeedback.show(context, 'Profile updated.');
    context.canPop() ? context.pop() : context.go(AppRoutes.profile);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.profile),
        title: const Text('Edit profile'),
      ),
      body: CenteredPage(
        child: Form(
          key: formKey,
          autovalidateMode: validateMode,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const Center(child: MyAvatarEditor(size: 124)),
              const SizedBox(height: 28),
              TextFormField(
                controller: _name,
                validator: Validators.name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 14),
              UsernameField(
                controller: _username,
                current: _original,
                onChanged: clearError,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _about,
                validator: Validators.about,
                maxLength: 120,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'About',
                  prefixIcon: Icon(Icons.format_quote_rounded),
                ),
              ),
              const SizedBox(height: 8),
              FormMessage(submitError?.message),
              const SizedBox(height: 20),
              AppButton(
                label: 'Save changes',
                isLoading: isSubmitting,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
