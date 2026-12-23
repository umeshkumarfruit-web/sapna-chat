import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/helpers/app_feedback.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../models/message_model.dart';
import '../../../../providers/app_providers.dart';
import '../../../../services/mock/sample_users.dart';
import '../../../../shared/components/action_sheet.dart';
import '../../../../shared/components/photo_picker.dart';
import '../../../../shared/widgets/pressable.dart';
import '../../controllers/chats_controller.dart';
import '../reply_quote.dart';
import 'emoji_panel.dart';
import 'recording_bar.dart';

enum _Attachment { gallery, camera, document }

class MessageComposer extends ConsumerStatefulWidget {
  const MessageComposer({
    required this.chatId,
    required this.onSubmit,
    required this.onCancelContext,
    this.replyingTo,
    this.editing,
    super.key,
  });

  final String chatId;
  final MessageModel? replyingTo;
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

  ChatsController get _chats => ref.read(chatsProvider.notifier);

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
  }

  Future<void> _sendPhoto(ImageSource source) async {
    final bytes = await pickPhoto(context, ref, source);
    if (bytes != null && mounted) _chats.sendImage(widget.chatId, bytes);
  }

  Future<void> _attach() async {
    final choice = await showActionSheet<_Attachment>(
      context,
      title: 'Attach',
      actions: const [
        SheetAction(
          icon: Icons.photo_library_outlined,
          label: 'Photo from gallery',
          value: _Attachment.gallery,
        ),
        SheetAction(
          icon: Icons.photo_camera_outlined,
          label: 'Take a photo',
          value: _Attachment.camera,
        ),
        SheetAction(
          icon: Icons.description_outlined,
          label: 'Sample document (preview)',
          value: _Attachment.document,
        ),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case _Attachment.gallery:
        await _sendPhoto(ImageSource.gallery);
      case _Attachment.camera:
        await _sendPhoto(ImageSource.camera);
      case _Attachment.document:
        _chats.sendDocumentPreview(widget.chatId);
      case null:
    }
  }

  void _finishRecording(Duration? length) {
    setState(() => _recording = false);
    if (length == null) return;
    _chats.sendVoicePreview(widget.chatId, length);
    AppFeedback.show(context, 'Preview only. No sound was recorded.');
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
        : message.senderId == SampleUsers.meId
        ? 'Replying to yourself'
        : 'Replying to ${ref.watch(usersProvider)[message.senderId]?.name}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: ReplyQuote(name: name, message: message),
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
          icon: const Icon(Icons.add_rounded, size: 28),
          onPressed: _attach,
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
          onPressed: () => _sendPhoto(ImageSource.camera),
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
