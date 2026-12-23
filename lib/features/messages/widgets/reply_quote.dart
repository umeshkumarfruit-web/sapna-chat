import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';

/// The quoted message inside a bubble and above the composer.
class ReplyQuote extends StatelessWidget {
  const ReplyQuote({
    required this.name,
    required this.reply,
    this.margin = EdgeInsets.zero,
    this.onTap,
    super.key,
  });

  final String name;
  final ReplyPreview reply;
  final EdgeInsets margin;

  /// Goes to the original.
  final VoidCallback? onTap;

  IconData? get _icon => switch (reply.type) {
    MessageType.image => Icons.photo_outlined,
    MessageType.video => Icons.videocam_outlined,
    MessageType.voice => Icons.mic_rounded,
    MessageType.document => Icons.description_outlined,
    MessageType.text || MessageType.system => null,
  };

  @override
  Widget build(BuildContext context) =>
      GestureDetector(onTap: onTap, child: _box(context));

  Widget _box(BuildContext context) => Container(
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
                  reply.summary,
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
        if (_icon case final icon? when reply.isAvailable)
          Padding(
            padding: const EdgeInsets.only(right: 11),
            child: Icon(icon, size: 20, color: context.palette.accentText),
          ),
      ],
    ),
  );
}
