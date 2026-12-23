import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_dimens.dart';
import '../../core/extensions/context_extensions.dart';

/// States plainly that something is a preview and what it does not do.
class PreviewNote extends StatelessWidget {
  const PreviewNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.md),
    decoration: BoxDecoration(
      color: context.palette.tint,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 19,
          color: context.palette.accentText,
        ),
        Expanded(
          child: Text(
            message,
            style: context.text.bodySmall?.copyWith(
              color: context.palette.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
