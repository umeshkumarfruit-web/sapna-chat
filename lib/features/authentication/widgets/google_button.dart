import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_assets.dart';
import '../../../shared/widgets/form_message.dart';
import '../data/auth_repository.dart';
import 'submit_state.dart';

/// Opens Google's sign-in page. The session arrives when the person returns.
class GoogleButton extends ConsumerStatefulWidget {
  const GoogleButton({this.canSubmit, super.key});

  /// Return false to stop, for example until the terms are accepted.
  final bool Function()? canSubmit;

  @override
  ConsumerState<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends ConsumerState<GoogleButton> with SubmitState {
  Future<void> _continue() async {
    if (!(widget.canSubmit?.call() ?? true)) return;
    await submit(ref.read(authRepositoryProvider).signInWithGoogle);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 54,
        child: OutlinedButton.icon(
          onPressed: isSubmitting ? null : _continue,
          icon: SvgPicture.asset(
            AppAssets.googleMark,
            width: 20,
            excludeFromSemantics: true,
          ),
          label: const Text('Continue with Google'),
        ),
      ),
      FormMessage(submitError?.message),
    ],
  );
}
