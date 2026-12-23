import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/phone_form.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  bool _accepted = false;

  bool _canSubmit() {
    if (!_accepted) {
      AppFeedback.show(context, 'Accept the terms to create an account.');
    }
    return _accepted;
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    canGoBack: true,
    title: 'Create your account',
    message:
        'Start with your mobile number. We confirm it with a one-time '
        'code and never show it to other people.',
    children: [
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _accepted,
        onChanged: (value) => setState(() => _accepted = value ?? false),
        title: const Text('I accept the terms and privacy policy'),
      ),
      const SizedBox(height: 10),
      PhoneForm(
        isNewAccount: true,
        buttonLabel: 'Create account',
        canSubmit: _canSubmit,
      ),
    ],
  );
}
