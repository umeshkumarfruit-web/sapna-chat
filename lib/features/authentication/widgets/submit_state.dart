import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';

/// Validates a form, shows the loading state while [submit] works, and keeps
/// the message when it fails.
mixin SubmitState<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool isSubmitting = false;
  bool hasTried = false;
  AppException? submitError;

  AutovalidateMode get validateMode =>
      hasTried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled;

  /// Returns true when [action] finished without an error.
  Future<bool> submit(Future<void> Function() action) async {
    if (isSubmitting) return false;
    setState(() {
      hasTried = true;
      submitError = null;
    });
    if (!(formKey.currentState?.validate() ?? true)) return false;
    FocusScope.of(context).unfocus();
    setState(() => isSubmitting = true);
    AppException? error;
    try {
      await action();
    } on Object catch (caught) {
      error = AppException.from(caught);
    }
    if (mounted) {
      setState(() {
        isSubmitting = false;
        submitError = error;
      });
    }
    return error == null;
  }

  void clearError() {
    if (submitError != null) setState(() => submitError = null);
  }
}
