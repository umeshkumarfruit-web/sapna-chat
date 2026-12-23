import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../models/user_model.dart';
import '../../../shared/widgets/app_button.dart';
import 'qr_placeholder.dart';

Future<void> showShareProfileSheet(BuildContext context, UserModel user) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const QrPlaceholder(),
              const SizedBox(height: 16),
              Text(user.name, style: context.text.titleLarge),
              Text('@${user.username}', style: context.text.bodyMedium),
              const SizedBox(height: 8),
              Text(
                'The code is a placeholder. It becomes scannable once profiles '
                'have public links.',
                textAlign: TextAlign.center,
                style: context.text.bodySmall,
              ),
              const SizedBox(height: 18),
              AppButton(
                label: 'Copy username',
                icon: Icons.copy_rounded,
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: '@${user.username}'),
                  );
                  if (!sheet.mounted) return;
                  Navigator.pop(sheet);
                  if (context.mounted) {
                    AppFeedback.show(context, 'Username copied.');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
