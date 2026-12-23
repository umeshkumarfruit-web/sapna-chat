import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/app_button.dart';
import 'chat_photo.dart';

/// Shows what is about to be sent. Returns the caption, or null to cancel.
Future<String?> showMediaPreview(
  BuildContext context,
  MessageType type,
  List<MessageMedia> files,
) => showModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _MediaPreview(type: type, files: files),
);

class _MediaPreview extends StatefulWidget {
  const _MediaPreview({required this.type, required this.files});

  final MessageType type;
  final List<MessageMedia> files;

  @override
  State<_MediaPreview> createState() => _MediaPreviewState();
}

class _MediaPreviewState extends State<_MediaPreview> {
  final _caption = TextEditingController();

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final files = widget.files;
    final isPhoto = widget.type == MessageType.image;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Text(switch ((widget.type, files.length)) {
              (MessageType.image, 1) => 'Send photo',
              (MessageType.image, final n) => 'Send $n photos',
              (MessageType.video, _) => 'Send video',
              _ => 'Send document',
            }, style: context.text.titleLarge),
            if (isPhoto)
              SizedBox(
                height: 260,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: files.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: (files[i].aspectRatio ?? 1).clamp(0.6, 1.3),
                      child: ChatPhoto(media: files[i]),
                    ),
                  ),
                ),
              )
            else
              for (final file in files)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    widget.type == MessageType.video
                        ? Icons.movie_outlined
                        : Icons.description_outlined,
                    color: context.palette.accentText,
                  ),
                  title: Text(
                    file.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(file.info),
                ),
            if (widget.type != MessageType.document)
              TextField(
                controller: _caption,
                maxLength: 1000,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Add a caption',
                  counterText: '',
                ),
              ),
            AppButton(
              label: 'Send',
              icon: Icons.send_rounded,
              onPressed: () => Navigator.pop(context, _caption.text),
            ),
          ],
        ),
      ),
    );
  }
}
