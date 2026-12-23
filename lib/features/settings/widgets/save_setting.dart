import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../models/user_settings_model.dart';
import '../providers/user_settings_provider.dart';

/// Saves a change to the account and says so if it failed.
Future<void> saveSetting(
  BuildContext context,
  WidgetRef ref,
  UserSettingsModel Function(UserSettingsModel settings) apply,
) async {
  try {
    await ref.read(userSettingsProvider.notifier).change(apply);
  } on AppException catch (error) {
    if (context.mounted) AppFeedback.show(context, error.message);
  }
}
