import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/dream_dots.dart';
import '../../../shared/widgets/state_views.dart';
import '../../settings/controllers/settings_controller.dart';
import '../controllers/chats_controller.dart';
import '../widgets/composer/message_composer.dart';
import '../widgets/conversation_app_bar.dart';
import '../widgets/forward_sheet.dart';
import '../widgets/message_actions_sheet.dart';
import '../widgets/message_list.dart';

class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({required this.chatId, super.key});

  final String chatId;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final DateTime _openedAt = DateTime.now();
  MessageModel? _replyingTo;
  MessageModel? _editing;

  ChatsController get _chats => ref.read(chatsProvider.notifier);

  void _startReply(MessageModel message) => setState(() {
    _replyingTo = message;
    _editing = null;
  });

  void _clearContext() => setState(() => _replyingTo = _editing = null);

  void _submit(String text) {
    final editing = _editing;
    if (editing != null) {
      _chats.edit(widget.chatId, editing.id, text);
    } else {
      _chats.sendText(widget.chatId, text, replyToId: _replyingTo?.id);
    }
    _clearContext();
  }

  Future<void> _showActions(MessageModel message) async {
    final choice = await showMessageActions(context, message);
    if (choice == null || !mounted) return;
    switch (choice) {
      case ReactionChoice(:final emoji):
        _chats.react(widget.chatId, message.id, emoji);
      case ActionChoice(:final action):
        await _run(action, message);
    }
  }

  Future<void> _run(MessageAction action, MessageModel message) async {
    switch (action) {
      case MessageAction.reply:
        _startReply(message);
      case MessageAction.forward:
        final ids = await showForwardSheet(context);
        if (ids == null || ids.isEmpty || !mounted) return;
        _chats.forward(message, ids);
        AppFeedback.show(
          context,
          'Forwarded to ${ids.length} ${ids.length == 1 ? 'chat' : 'chats'}.',
        );
      case MessageAction.copy:
        await Clipboard.setData(ClipboardData(text: message.text));
        if (mounted) AppFeedback.show(context, 'Copied.');
      case MessageAction.edit:
        setState(() {
          _editing = message;
          _replyingTo = null;
        });
      case MessageAction.deleteForMe:
        final ok = await AppFeedback.confirm(
          context,
          title: 'Delete for you?',
          message: 'Other people in this chat will still see the message.',
          action: 'Delete',
          destructive: true,
        );
        if (ok) _chats.deleteForMe(widget.chatId, message.id);
      case MessageAction.deleteForEveryone:
        final ok = await AppFeedback.confirm(
          context,
          title: 'Delete for everyone?',
          message: 'A note will show that a message was deleted.',
          action: 'Delete',
          destructive: true,
        );
        if (ok) _chats.deleteForEveryone(widget.chatId, message.id);
    }
  }

  Future<void> _onMenu(ConversationMenu item, ChatModel chat) async {
    switch (item) {
      case ConversationMenu.profile:
        unawaited(context.push(AppRoutes.user(chat.memberIds.first)));
      case ConversationMenu.mute:
        _chats.toggleMute(chat.id);
      case ConversationMenu.wallpaper:
        unawaited(context.push(AppRoutes.settingsWallpaper));
      case ConversationMenu.clear:
        final ok = await AppFeedback.confirm(
          context,
          title: 'Clear this chat?',
          message: 'Messages are removed from this preview until you restart.',
          action: 'Clear chat',
          destructive: true,
        );
        if (ok) _chats.clearChat(chat.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider(widget.chatId));
    if (chat == null) {
      final loading = ref.watch(chatsProvider).isLoading;
      return Scaffold(
        appBar: AppBar(),
        body: loading
            ? const Center(child: DreamDots())
            : const EmptyState(
                title: 'Chat not found',
                message: 'This conversation is not on this device.',
              ),
      );
    }
    // Opening a chat reads it, also when it opened before the data arrived.
    if (chat.unreadCount > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _chats.markRead(chat.id);
      });
    }
    final messages = ref.watch(messagesProvider(widget.chatId));
    final wallpaper = ref.watch(settingsProvider.select((s) => s.wallpaper));

    return Scaffold(
      backgroundColor: wallpaper.color(context),
      appBar: ConversationAppBar(
        chat: chat,
        onMenu: (item) => _onMenu(item, chat),
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? EmptyState(
                    size: 140,
                    title: 'Start the conversation',
                    message: 'Say hello to ${chat.title}.',
                  )
                : MessageList(
                    chat: chat,
                    messages: messages,
                    openedAt: _openedAt,
                    showPattern: wallpaper.hasPattern,
                    onActions: _showActions,
                    onReply: _startReply,
                    onReact: (m, emoji) =>
                        _chats.react(widget.chatId, m.id, emoji),
                  ),
          ),
          MessageComposer(
            chatId: widget.chatId,
            replyingTo: _replyingTo,
            editing: _editing,
            onCancelContext: _clearContext,
            onSubmit: _submit,
          ),
        ],
      ),
    );
  }
}
