import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/preview_note.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/phone_form.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(authProvider.select((state) => state.notice));
    return AuthScaffold(
      showLogo: true,
      title: 'Welcome back',
      message: 'Log in with your mobile number. We send you a one-time code.',
      children: [
        if (notice != null) ...[
          PreviewNote(notice),
          const SizedBox(height: AppSpace.lg),
        ],
        const PhoneForm(isNewAccount: false, buttonLabel: 'Send code'),
        const SizedBox(height: AppSpace.lg),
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
}
