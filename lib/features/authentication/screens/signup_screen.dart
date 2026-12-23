import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_button.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/password_field.dart';
import '../widgets/submit_state.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> with SubmitState {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _accepted = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _create() {
    if (!_accepted) {
      formKey.currentState?.validate();
      AppFeedback.show(context, 'Accept the terms to create an account.');
      return;
    }
    submit(() {
      final user = ref.read(currentUserProvider);
      ref
          .read(currentUserProvider.notifier)
          .update(user.copyWith(name: _name.text.trim()));
      context.push(AppRoutes.phone);
    });
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    canGoBack: true,
    title: 'Create your account',
    message: 'It takes about a minute.',
    children: [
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
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            TextFormField(
              controller: _email,
              validator: Validators.email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Email address',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            PasswordField(
              controller: _password,
              label: 'Password',
              validator: Validators.password,
              isNew: true,
            ),
            PasswordField(
              controller: _confirm,
              label: 'Confirm password',
              isNew: true,
              validator: (v) => Validators.confirmPassword(v, _password.text),
              onSubmitted: _create,
            ),
          ],
        ),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _accepted,
        onChanged: (v) => setState(() => _accepted = v ?? false),
        title: const Text('I accept the terms and privacy policy'),
      ),
      const SizedBox(height: 10),
      AppButton(
        label: 'Create account',
        isLoading: isSubmitting,
        onPressed: _create,
      ),
    ],
  );
}
