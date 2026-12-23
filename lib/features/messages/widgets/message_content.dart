import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../../media_sharing/data/chat_media_repository.dart';
import '../../media_sharing/widgets/chat_photo.dart';
import '../../media_sharing/widgets/photo_viewer.dart';
import '../../media_sharing/widgets/video_view.dart';
import '../../voice_notes/widgets/voice_note.dart';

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
      MessageType.text || MessageType.system => Text(
        message.summary,
        style: context.text.bodyMedium,
      ),
      MessageType.image || MessageType.video => _Picture(message: message),
      MessageType.voice => VoiceNote(message: message),
      MessageType.document => _Document(message: message),
    };
  }
}

/// A photo, or the first picture of a video, with its caption.
class _Picture extends StatelessWidget {
  const _Picture({required this.message});

  static const double _width = 260;
  final MessageModel message;

  @override
  Widget build(BuildContext context) {
    final media = message.media!;
    final isVideo = message.type == MessageType.video;
    final label = isVideo ? 'Video' : 'Photo';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: 'Open ${label.toLowerCase()}',
          child: GestureDetector(
            onTap: message.isSaved
                ? () => showMediaViewer(context, message)
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: SizedBox(
                width: _width,
                height: _width / (media.aspectRatio ?? 1.2).clamp(0.75, 1.8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isVideo)
                      VideoThumbnail(media: media)
                    else
                      Hero(
                        tag: 'photo-${message.id}',
                        child: ChatPhoto(
                          media: media,
                          label: message.text.isEmpty
                              ? label
                              : '$label: ${message.text}',
                        ),
                      ),
                    if (!message.isSaved && !message.hasFailed)
                      const ColoredBox(
                        color: Colors.black38,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            semanticsLabel: 'Uploading',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (message.text.isNotEmpty)
          Container(
            width: _width,
            padding: const EdgeInsets.fromLTRB(8, 7, 8, 0),
            child: Text(message.text, style: context.text.bodyMedium),
          ),
      ],
    );
  }
}

class _Document extends ConsumerWidget {
  const _Document({required this.message});

  final MessageModel message;

  /// The browser, or the app that the phone uses for this type, opens it.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final media = message.media!;
    var error = 'No app here can open this file.';
    try {
      final link = await ref
          .read(chatMediaRepositoryProvider)
          .link(media.path, downloadName: media.fileName);
      if (await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on AppException catch (e) {
      error = e.message;
    }
    if (context.mounted) AppFeedback.show(context, error);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => InkWell(
    onTap: message.isSaved ? () => _open(context, ref) : null,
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
          alignment: Alignment.center,
          child: message.isSaved || message.hasFailed
              ? const Icon(
                  Icons.description_rounded,
                  color: Colors.white,
                  size: 23,
                )
              : const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                    semanticsLabel: 'Uploading',
                  ),
                ),
        ),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                message.media!.fileName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall,
              ),
              Text(
                message.media!.info,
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
