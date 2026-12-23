import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../services/supabase_service.dart';
import '../../../shared/widgets/preview_note.dart';
import '../widgets/auth_scaffold.dart';

/// Shown when the build has no usable Supabase keys. There is no way past it,
/// because signing in without a backend would be fake.
class SetupRequiredScreen extends ConsumerWidget {
  const SetupRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem =
        ref.watch(configurationProblemProvider) ?? ConfigurationProblem.missing;
    return AuthScaffold(
      showLogo: true,
      title: 'Connect Supabase',
      message: 'This build is not connected to a backend yet.',
      children: [
        PreviewNote(problem.message),
        const SizedBox(height: AppSpace.xl),
        Text('For developers', style: context.text.titleMedium),
        const SizedBox(height: 8),
        const Text(
          '1. Copy .env.example to .env.development and add your keys.\n'
          '2. Run: flutter run --dart-define-from-file=.env.development\n\n'
          'SUPABASE_SETUP.md explains every step.',
        ),
      ],
    );
  }
}
