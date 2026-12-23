import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/preview_note.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/password_field.dart';
import '../widgets/submit_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SubmitState {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _login() => submit(() => context.go(AppRoutes.chats));

  @override
  Widget build(BuildContext context) => AuthScaffold(
    showLogo: true,
    title: 'Welcome back',
    message: 'Log in to pick up where you left off.',
    children: [
      Form(
        key: formKey,
        autovalidateMode: validateMode,
        child: AutofillGroup(
          child: Column(
            spacing: 14,
            children: [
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
                onSubmitted: _login,
              ),
            ],
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => AppFeedback.comingLater(context, 'Password reset'),
          child: const Text('Forgot password?'),
        ),
      ),
      const SizedBox(height: 4),
      AppButton(label: 'Log in', isLoading: isSubmitting, onPressed: _login),
      const _OrDivider(),
      OutlinedButton.icon(
        onPressed: () => context.push(AppRoutes.phone),
        icon: const Icon(Icons.phone_iphone_rounded),
        label: const Text('Continue with mobile'),
      ),
      const SizedBox(height: AppSpace.lg),
      const PreviewNote(
        'Preview: accounts are not connected yet. Any correctly formatted '
        'email and password opens the app.',
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('New to Sapna Chat?', style: context.text.bodyMedium),
          TextButton(
            onPressed: () => context.push(AppRoutes.signup),
            child: const Text('Create account'),
          ),
        ],
      ),
    ],
  );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(
      spacing: 14,
      children: [
        const Expanded(child: Divider()),
        Text('or', style: context.text.bodySmall),
        const Expanded(child: Divider()),
      ],
    ),
  );
}
