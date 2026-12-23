import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/app_image.dart';
import 'photo_viewer.dart';
import 'voice_note.dart';

/// The body of a bubble for each message type.
class MessageContent extends StatelessWidget {
  const MessageContent({
    required this.message,
    required this.isMine,
    super.key,
  });

  final MessageModel message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    if (message.isDeleted) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(
            Icons.block_rounded,
            size: 17,
            color: context.palette.textSecondary,
          ),
          Flexible(
            child: Text(
              message.summary,
              style: context.text.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                color: context.palette.textSecondary,
              ),
            ),
          ),
        ],
      );
    }
    return switch (message.type) {
      MessageType.text => Text(message.text, style: context.text.bodyMedium),
      MessageType.image => _Photo(message: message),
      MessageType.voice => VoiceNote(message: message),
      MessageType.document => _Document(message: message),
    };
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.message});

  final MessageModel message;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GestureDetector(
        onTap: () => showPhotoViewer(context, message),
        child: Hero(
          tag: 'photo-${message.id}',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              width: 260,
              height: 230,
              child: AppImage(
                source: message.imageAsset,
                bytes: message.imageBytes,
                label: message.text.isEmpty
                    ? 'Photo'
                    : 'Photo: ${message.text}',
              ),
            ),
          ),
        ),
      ),
      if (message.text.isNotEmpty)
        Container(
          width: 260,
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 0),
          child: Text(message.text, style: context.text.bodyMedium),
        ),
    ],
  );
}

class _Document extends StatelessWidget {
  const _Document({required this.message});

  final MessageModel message;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => AppFeedback.comingLater(context, 'Opening documents'),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 11,
      children: [
        Container(
          width: 42,
          height: 46,
          decoration: BoxDecoration(
            gradient: AppColors.brandGradient,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.description_rounded,
            color: Colors.white,
            size: 23,
          ),
        ),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                message.fileName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall,
              ),
              Text(
                message.fileInfo,
                style: context.text.labelSmall?.copyWith(
                  color: context.palette.textPrimary.withValues(alpha: 0.66),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
