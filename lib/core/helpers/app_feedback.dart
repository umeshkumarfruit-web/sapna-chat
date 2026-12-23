import 'package:material_ui/material_ui.dart';

import '../extensions/context_extensions.dart';

/// Snack bars and confirmation dialogs with one consistent look.
abstract final class AppFeedback {
  static void show(
    BuildContext context,
    String message, {
    IconData? icon,
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        width: context.isCompact ? null : 420,
        duration: const Duration(seconds: 3),
        persist: false,
        action: action,
        content: Row(
          spacing: 10,
          children: [
            if (icon != null) Icon(icon, color: Colors.white, size: 20),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  /// Says plainly that [feature] needs a later phase.
  static void comingLater(BuildContext context, String feature) => show(
    context,
    '$feature needs the backend, which comes in a later phase.',
    icon: Icons.schedule_rounded,
  );

  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
    bool destructive = false,
  }) async {
    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close dialog',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (context, _, _) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: destructive
                ? TextButton.styleFrom(foregroundColor: context.colors.error)
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
