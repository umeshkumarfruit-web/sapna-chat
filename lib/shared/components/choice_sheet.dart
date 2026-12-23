import 'package:material_ui/material_ui.dart';

import '../../core/extensions/context_extensions.dart';

/// A single-choice bottom sheet.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required T selected,
  required String Function(T option) label,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(title, style: context.text.titleLarge),
          ),
          for (final option in options)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              selected: option == selected,
              title: Text(label(option), style: context.text.bodyLarge),
              trailing: option == selected
                  ? Icon(
                      Icons.check_circle_rounded,
                      color: context.colors.primary,
                    )
                  : null,
              onTap: () => Navigator.pop(context, option),
            ),
          const SizedBox(height: 10),
        ],
      ),
    ),
  ),
);
