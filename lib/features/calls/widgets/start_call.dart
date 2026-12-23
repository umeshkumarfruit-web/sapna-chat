import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../models/call_model.dart';
import '../../../models/user_model.dart';
import '../controllers/call_controller.dart';

/// Calls a friend. The call screen opens by itself, see `CallHost`.
void startCall(
  BuildContext context,
  WidgetRef ref,
  UserModel user,
  CallType type,
) => unawaited(() async {
  try {
    await ref.read(callProvider.notifier).start(user, type);
  } on AppException catch (error) {
    if (context.mounted) AppFeedback.show(context, error.message);
  }
}());
