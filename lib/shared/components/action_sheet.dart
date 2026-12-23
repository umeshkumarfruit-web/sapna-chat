import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';

class SheetAction<T> {
  const SheetAction({
    required this.icon,
    required this.label,
    required this.value,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final T value;
  final bool isDestructive;
}

/// A bottom sheet with a list of actions and an optional [header].
Future<T?> showActionSheet<T>(
  BuildContext context, {
  required List<SheetAction<T>> actions,
  String? title,
  Widget? header,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(title, style: context.text.titleLarge),
            ),
          ?header,
          for (final action in actions)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(
                action.icon,
                color: action.isDestructive
                    ? context.colors.error
                    : context.palette.textPrimary,
              ),
              title: Text(
                action.label,
                style: context.text.bodyLarge?.copyWith(
                  color: action.isDestructive ? context.colors.error : null,
                ),
              ),
              onTap: () => Navigator.pop(context, action.value),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  ),
);
