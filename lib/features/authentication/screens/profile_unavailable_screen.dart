import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../shared/widgets/app_button.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/sign_out_provider.dart';
import '../widgets/auth_scaffold.dart';

/// Signed in, but the profile did not load, usually because of no internet.
class ProfileUnavailableScreen extends ConsumerWidget {
  const ProfileUnavailableScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final error = profile.error;
    return AuthScaffold(
      showLogo: true,
      title: 'We could not load your account',
      message: error == null
          ? 'Trying again now.'
          : AppException.from(error).message,
      children: [
        AppButton(
          label: 'Try again',
          isLoading: profile.isLoading,
          onPressed: () => ref.invalidate(profileProvider),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: ref.read(signOutProvider),
          child: const Text('Log out'),
        ),
      ],
    );
  }
}
