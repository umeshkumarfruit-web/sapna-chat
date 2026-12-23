import 'package:material_ui/material_ui.dart';

import '../../../config/app_config.dart';

/// Validates a form, shows the loading state briefly, then continues.
/// A later phase replaces the wait with a real request.
mixin SubmitState<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool isSubmitting = false;
  bool hasTried = false;

  AutovalidateMode get validateMode =>
      hasTried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled;

  Future<void> submit(VoidCallback onDone) async {
    if (isSubmitting) return;
    setState(() => hasTried = true);
    if (!(formKey.currentState?.validate() ?? true)) return;
    FocusScope.of(context).unfocus();
    setState(() => isSubmitting = true);
    await Future<void>.delayed(AppConfig.mockLatency);
    if (!mounted) return;
    setState(() => isSubmitting = false);
    onDone();
  }
}
