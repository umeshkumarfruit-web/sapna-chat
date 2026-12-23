import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/app_image.dart';

/// The quoted message inside a bubble and above the composer.
class ReplyQuote extends StatelessWidget {
  const ReplyQuote({
    required this.name,
    required this.message,
    this.margin = EdgeInsets.zero,
    super.key,
  });

  final String name;
  final MessageModel message;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.primary.withValues(alpha: 0.11),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium?.copyWith(
                    color: context.palette.accentText,
                  ),
                ),
                Text(
                  message.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: context.palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (message.type == MessageType.image && !message.isDeleted)
          SizedBox.square(
            dimension: 48,
            child: AppImage(
              source: message.imageAsset,
              bytes: message.imageBytes,
            ),
          ),
      ],
    ),
  );
}
