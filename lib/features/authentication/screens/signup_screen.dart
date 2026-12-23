import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../shared/widgets/legal_links.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/google_button.dart';
import '../widgets/phone_form.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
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
    message: ref.watch(phoneLoginProvider)
        ? 'Start with your mobile number. We confirm it with a one-time '
              'code and never show it to other people.'
        : 'Start with your Google account. We never show your email to other '
              'people.',
    children: [
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _accepted,
        onChanged: (value) => setState(() => _accepted = value ?? false),
        title: const Text('I accept the terms and privacy policy'),
      ),
      const LegalLinks(),
      const SizedBox(height: 10),
      if (ref.watch(phoneLoginProvider)) ...[
        PhoneForm(
          isNewAccount: true,
          buttonLabel: 'Create account',
          canSubmit: _canSubmit,
        ),
        const SizedBox(height: 14),
      ],
      GoogleButton(canSubmit: _canSubmit),
    ],
  );
}
