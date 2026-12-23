import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/avatar_editor.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/centered_page.dart';
import '../../../shared/widgets/preview_note.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _about;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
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

  void _save() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final user = ref.read(currentUserProvider);
    ref
        .read(currentUserProvider.notifier)
        .update(
          user.copyWith(
            name: _name.text.trim(),
            username: _username.text.trim(),
            about: _about.text.trim(),
          ),
        );
    AppFeedback.show(context, 'Profile updated on this device.');
    context.canPop() ? context.pop() : context.go(AppRoutes.profile);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final taken = {
      for (final user in ref.watch(usersProvider).values)
        if (user.id != me.id) user.username,
    };
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.profile),
        title: const Text('Edit profile'),
      ),
      body: CenteredPage(
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const Center(child: AvatarEditor(size: 124)),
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
              TextFormField(
                controller: _username,
                validator: (v) => Validators.username(v, taken: taken),
                autocorrect: false,
                inputFormatters: [LengthLimitingTextInputFormatter(20)],
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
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
              const PreviewNote(
                'Preview: changes stay in memory and reset when you restart.',
              ),
              const SizedBox(height: 20),
              AppButton(label: 'Save changes', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
