import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/message_model.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/components/action_sheet.dart';
import '../../../shared/components/photo_picker.dart';
import '../../../shared/widgets/pressable.dart';
import '../../media_sharing/data/media_reader.dart';
import '../../media_sharing/data/media_rules.dart';
import '../../media_sharing/widgets/media_preview.dart';
import '../../voice_notes/widgets/recording_bar.dart';
import '../controllers/outbox_controller.dart';
import '../controllers/typing_controller.dart';
import 'emoji_panel.dart';
import 'reply_quote.dart';

enum _Attachment { gallery, camera, video, document }

class MessageComposer extends ConsumerStatefulWidget {
  const MessageComposer({
    required this.chatId,
    required this.onSubmit,
    required this.onCancelContext,
    this.replyName = '',
    this.replyingTo,
    this.editing,
    super.key,
  });

  final String chatId;
  final MessageModel? replyingTo;

  /// Who wrote the message that is being answered.
  final String replyName;
  final MessageModel? editing;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancelContext;

  @override
  ConsumerState<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends ConsumerState<MessageComposer> {
  final _text = TextEditingController();
  late final FocusNode _focus = FocusNode(onKeyEvent: _onKey);
  bool _showEmoji = false;
  bool _recording = false;

  bool _isReading = false;

  TypingController get _typing =>
      ref.read(typingProvider(widget.chatId).notifier);

  @override
  void didUpdateWidget(MessageComposer old) {
    super.didUpdateWidget(old);
    final editing = widget.editing;
    if (editing != null && editing.id != old.editing?.id) {
      _text.value = TextEditingValue(
        text: editing.text,
        selection: TextSelection.collapsed(offset: editing.text.length),
      );
      _focus.requestFocus();
    } else if (editing == null && old.editing != null) {
      _text.clear();
    }
    if (widget.replyingTo != null && old.replyingTo == null) {
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// With a hardware keyboard, Enter sends and Shift+Enter adds a line.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.enter ||
        HardwareKeyboard.instance.isShiftPressed ||
        _text.value.isComposingRangeValid) {
      return KeyEventResult.ignored;
    }
    _send();
    return KeyEventResult.handled;
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    widget.onSubmit(text);
    _text.clear();
    _typing.stopped();
  }

  void _toggleEmoji() {
    setState(() => _showEmoji = !_showEmoji);
    _showEmoji ? _focus.unfocus() : _focus.requestFocus();
  }

  void _insert(String emoji) {
    final value = _text.value;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _text.value = TextEditingValue(
      text: value.text.replaceRange(at.start, at.end, emoji),
      selection: TextSelection.collapsed(offset: at.start + emoji.length),
    );
    _typing.typed();
  }

  /// Checks the files, shows them with a caption, and sends them.
  Future<void> _sendFiles(
    MessageType type,
    Future<List<MessageMedia>> Function(MediaReader reader) read,
  ) async {
    if (_isReading) return;
    setState(() => _isReading = true);
    var files = const <MessageMedia>[];
    try {
      files = await read(ref.read(mediaReaderProvider));
    } on AppException catch (error) {
      if (mounted) AppFeedback.show(context, error.message);
    } finally {
      if (mounted) setState(() => _isReading = false);
    }
    if (files.isEmpty || !mounted) return;
    final caption = await showMediaPreview(context, type, files);
    if (caption == null || !mounted) return;
    final outbox = ref.read(outboxProvider.notifier);
    for (final (i, file) in files.indexed) {
      outbox.sendMedia(
        widget.chatId,
        type,
        file,
        caption: i == 0 ? caption : '',
        replyTo: i == 0 ? widget.replyingTo : null,
      );
    }
    widget.onCancelContext();
  }

  Future<void> _sendPicked(
    MessageType type,
    Future<List<XFile>> Function() pick,
  ) => _sendFiles(
    type,
    (reader) async => [
      for (final file in await pick()) await reader.read(type, file),
    ],
  );

  Future<void> _takePhoto() => _sendFiles(MessageType.image, (reader) async {
    final bytes = await pickPhoto(context, ref, ImageSource.camera);
    return [
      if (bytes != null) await reader.readBytes(MessageType.image, bytes),
    ];
  });

  Future<void> _attach() async {
    final choice = await showActionSheet<_Attachment>(
      context,
      title: 'Attach',
      actions: const [
        SheetAction(
          icon: Icons.photo_library_outlined,
          label: 'Photos',
          value: _Attachment.gallery,
        ),
        SheetAction(
          icon: Icons.photo_camera_outlined,
          label: 'Take a photo',
          value: _Attachment.camera,
        ),
        SheetAction(
          icon: Icons.videocam_outlined,
          label: 'Video',
          value: _Attachment.video,
        ),
        SheetAction(
          icon: Icons.description_outlined,
          label: 'Document',
          value: _Attachment.document,
        ),
      ],
    );
    if (!mounted) return;
    final media = ref.read(mediaServiceProvider);
    switch (choice) {
      case _Attachment.gallery:
        await _sendPicked(MessageType.image, media.pickPhotos);
      case _Attachment.camera:
        await _takePhoto();
      case _Attachment.video:
        await _sendPicked(MessageType.video, media.pickVideo);
      case _Attachment.document:
        await _sendPicked(
          MessageType.document,
          () => media.pickDocuments(MediaRules.documents.keys.toList()),
        );
      case null:
    }
  }

  void _finishRecording(MessageMedia? note) {
    setState(() => _recording = false);
    if (note == null) return;
    ref
        .read(outboxProvider.notifier)
        .sendMedia(
          widget.chatId,
          MessageType.voice,
          note,
          replyTo: widget.replyingTo,
        );
    widget.onCancelContext();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_showEmoji,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _showEmoji = false);
    },
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.theme.scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: context.palette.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: AppMotion.fast,
              alignment: Alignment.bottomCenter,
              curve: Curves.easeOut,
              child: _contextBar(),
            ),
            if (_recording)
              RecordingBar(onFinished: _finishRecording)
            else
              _inputRow(),
            AnimatedSize(
              duration: AppMotion.medium,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _showEmoji && !_recording
                  ? EmojiPanel(onSelected: _insert)
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _contextBar() {
    final message = widget.editing ?? widget.replyingTo;
    if (message == null) return const SizedBox(width: double.infinity);
    final name = widget.editing != null
        ? 'Editing message'
        : 'Replying to ${widget.replyName}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: ReplyQuote(name: name, reply: ReplyPreview.of(message)),
          ),
          IconButton(
            tooltip: 'Cancel',
            icon: const Icon(Icons.close_rounded),
            onPressed: widget.onCancelContext,
          ),
        ],
      ),
    );
  }

  Widget _inputRow() => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        IconButton(
          tooltip: 'Attach',
          icon: _isReading
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                )
              : const Icon(Icons.add_rounded, size: 28),
          onPressed: _isReading || widget.editing != null ? null : _attach,
        ),
        Expanded(child: _field()),
        const SizedBox(width: 8),
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (_, value, _) => _SendOrRecord(
            canSend: value.text.trim().isNotEmpty,
            isEditing: widget.editing != null,
            onSend: _send,
            onRecord: () => setState(() {
              _recording = true;
              _showEmoji = false;
            }),
          ),
        ),
      ],
    ),
  );

  Widget _field() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: _text,
      focusNode: _focus,
      minLines: 1,
      maxLines: 5,
      textCapitalization: TextCapitalization.sentences,
      keyboardType: TextInputType.multiline,
      style: context.text.bodyMedium,
      onTap: () => setState(() => _showEmoji = false),
      onChanged: (text) =>
          text.trim().isEmpty ? _typing.stopped() : _typing.typed(),
      decoration: InputDecoration(
        hintText: 'Message',
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        prefixIcon: IconButton(
          tooltip: _showEmoji ? 'Show keyboard' : 'Emoji',
          icon: Icon(
            _showEmoji
                ? Icons.keyboard_outlined
                : Icons.emoji_emotions_outlined,
          ),
          onPressed: _toggleEmoji,
        ),
        suffixIcon: IconButton(
          tooltip: 'Camera',
          icon: const Icon(Icons.photo_camera_outlined),
          onPressed: widget.editing != null ? null : _takePhoto,
        ),
      ),
    );
  }
}

class _SendOrRecord extends StatelessWidget {
  const _SendOrRecord({
    required this.canSend,
    required this.isEditing,
    required this.onSend,
    required this.onRecord,
  });

  final bool canSend;
  final bool isEditing;
  final VoidCallback onSend;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.88,
    child: Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(
        gradient: AppColors.brandGradient,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        tooltip: canSend
            ? (isEditing ? 'Save edit' : 'Send')
            : 'Record a voice note',
        color: Colors.white,
        onPressed: canSend ? onSend : onRecord,
        icon: AnimatedSwitcher(
          duration: AppMotion.fast,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Icon(
            key: ValueKey((canSend, isEditing)),
            canSend
                ? (isEditing ? Icons.check_rounded : Icons.send_rounded)
                : Icons.mic_rounded,
          ),
        ),
      ),
    ),
  );
}
