import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/legal_links.dart';
import '../../../shared/widgets/preview_note.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/google_button.dart';
import '../widgets/phone_form.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(authProvider.select((state) => state.notice));
    final hasPhone = ref.watch(phoneLoginProvider);
    return AuthScaffold(
      showLogo: true,
      title: hasPhone ? 'Welcome back' : 'Welcome',
      message: hasPhone
          ? 'Log in with your mobile number. We send you a one-time code.'
          : 'Use your Google account to log in or to create your profile.',
      children: [
        if (notice != null) ...[
          PreviewNote(notice),
          const SizedBox(height: AppSpace.lg),
        ],
        if (!hasPhone) ...[
          const GoogleButton(),
          const SizedBox(height: AppSpace.lg),
          Text(
            'By continuing you accept the terms and privacy policy.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall,
          ),
          const LegalLinks(),
        ] else ...[
          const PhoneForm(isNewAccount: false, buttonLabel: 'Send code'),
          const SizedBox(height: AppSpace.md),
          const GoogleButton(),
          const SizedBox(height: AppSpace.md),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'New to ${AppConfig.appName}?',
                style: context.text.bodyMedium,
              ),
              TextButton(
                onPressed: () => context.push(AppRoutes.signup),
                child: const Text('Create account'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
