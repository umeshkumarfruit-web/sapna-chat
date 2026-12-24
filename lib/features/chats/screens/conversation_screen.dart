import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/dream_dots.dart';
import '../../../shared/widgets/state_views.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../message_reactions/widgets/reaction_row.dart';
import '../../messages/controllers/conversation_controller.dart';
import '../../messages/controllers/outbox_controller.dart';
import '../../messages/screens/message_search_screen.dart';
import '../../messages/widgets/forward_sheet.dart';
import '../../messages/widgets/message_actions_sheet.dart';
import '../../messages/widgets/message_composer.dart';
import '../../messages/widgets/message_info_sheet.dart';
import '../../messages/widgets/message_list.dart';
import '../../settings/controllers/settings_controller.dart';
import '../controllers/chats_controller.dart';
import '../widgets/conversation_app_bar.dart';

class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({required this.chatId, this.jumpTo, super.key});

  final String chatId;

  /// The place of a message to show first, from a search.
  final int? jumpTo;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final DateTime _openedAt = DateTime.now();
  final _list = GlobalKey<MessageListState>();
  late final AppLifecycleListener _lifecycle;
  final Set<String> _selected = {};
  MessageModel? _replyingTo;
  MessageModel? _editing;
  int? _jumpTo;

  ConversationController get _conversation =>
      ref.read(conversationProvider(widget.chatId).notifier);
  ChatsController get _chats => ref.read(chatsProvider.notifier);
  String get _me => ref.read(userIdProvider) ?? '';

  @override
  void initState() {
    super.initState();
    _jumpTo = widget.jumpTo;
    // Coming back to the app reads what arrived meanwhile.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void didUpdateWidget(ConversationScreen old) {
    super.didUpdateWidget(old);
    if (widget.jumpTo != old.jumpTo) _jumpTo = widget.jumpTo;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Runs [action] and says why when it does not work.
  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } on AppException catch (error) {
      if (mounted) AppFeedback.show(context, error.message);
    }
  }

  void _startReply(MessageModel message) => setState(() {
    _replyingTo = message;
    _editing = null;
  });

  void _clearContext() => setState(() => _replyingTo = _editing = null);

  void _submit(String text) {
    final editing = _editing;
    if (editing == null) {
      ref
          .read(outboxProvider.notifier)
          .sendText(widget.chatId, text, replyTo: _replyingTo);
    } else if (text != editing.text) {
      unawaited(_try(() => _conversation.edit(editing, text)));
    }
    _clearContext();
  }

  void _toggleSelected(MessageModel message) {
    if (!message.isSaved) return;
    setState(() {
      if (!_selected.remove(message.id)) _selected.add(message.id);
    });
  }

  Future<void> _showActions(MessageModel message, ChatModel chat) async {
    final choice = await showMessageActions(
      context,
      message,
      me: _me,
      canWrite: chat.canWrite,
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case ReactionChoice(:final emoji):
        await _try(() => _conversation.react(message, emoji));
      case ActionChoice(:final action):
        await _run(action, message);
    }
  }

  Future<void> _showReactions(MessageModel message, ChatModel chat) async {
    final remove = await showReactions(context, chat, message);
    final mine = message.reactions[_me];
    if (remove != true || mine == null || !mounted) return;
    await _try(() => _conversation.react(message, mine));
  }

  Future<void> _copy(List<MessageModel> messages) async {
    final text = [
      for (final m in messages)
        if (m.text.isNotEmpty) m.text,
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) AppFeedback.show(context, 'Copied.');
  }

  Future<void> _forward(List<MessageModel> messages) async {
    final ids = await showForwardSheet(context);
    if (ids == null || ids.isEmpty || !mounted) return;
    setState(_selected.clear);
    await _try(() async {
      await _conversation.forward(messages, ids);
      if (!mounted) return;
      AppFeedback.show(
        context,
        'Forwarded to ${ids.length} ${ids.length == 1 ? 'chat' : 'chats'}.',
      );
    });
  }

  Future<void> _deleteForMe(List<MessageModel> messages) async {
    final ok = await AppFeedback.confirm(
      context,
      title: messages.length == 1
          ? 'Delete for you?'
          : 'Delete ${messages.length} messages for you?',
      message: 'The other person will still see what you delete here.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(_selected.clear);
    await _try(() => _conversation.deleteForMe(messages));
  }

  Future<void> _run(MessageAction action, MessageModel message) async {
    final outbox = ref.read(outboxProvider.notifier);
    switch (action) {
      case MessageAction.reply:
        _startReply(message);
      case MessageAction.forward:
        await _forward([message]);
      case MessageAction.copy:
        await _copy([message]);
      case MessageAction.edit:
        setState(() {
          _editing = message;
          _replyingTo = null;
        });
      case MessageAction.info:
        await showMessageInfo(context, message);
      case MessageAction.select:
        _toggleSelected(message);
      case MessageAction.deleteForMe:
        await _deleteForMe([message]);
      case MessageAction.deleteForEveryone:
        final ok = await AppFeedback.confirm(
          context,
          title: 'Delete for everyone?',
          message: 'A note will show that a message was deleted.',
          action: 'Delete',
          destructive: true,
        );
        if (ok && mounted) {
          await _try(() => _conversation.deleteForEveryone(message));
        }
      case MessageAction.retry:
        outbox.retry(message);
      case MessageAction.discard:
        outbox.discard(message);
    }
  }

  Future<void> _onMenu(ConversationMenu item, ChatModel chat) async {
    switch (item) {
      case ConversationMenu.profile:
        unawaited(context.push(AppRoutes.user(chat.peer.id)));
      case ConversationMenu.search:
        final found = await showMessageSearch(context, chat.id);
        if (found != null && mounted) {
          await _list.currentState?.jumpTo(found.seq);
        }
      case ConversationMenu.mute:
        await _try(() => _chats.toggleMute(chat));
      case ConversationMenu.wallpaper:
        unawaited(context.push(AppRoutes.settingsWallpaper));
      case ConversationMenu.clear:
        final ok = await AppFeedback.confirm(
          context,
          title: 'Clear this chat?',
          message:
              'All messages are removed for you. The other person keeps '
              'theirs.',
          action: 'Clear chat',
          destructive: true,
        );
        if (ok && mounted) await _try(() => _chats.clear(chat.id));
    }
  }

  /// Marks what is on screen as read: only while this page is really visible.
  void _read(ChatModel chat, List<MessageModel> messages) {
    final isResumed = switch (WidgetsBinding.instance.lifecycleState) {
      null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
      _ => false,
    };
    if (!isResumed || !TickerMode.valuesOf(context).enabled) return;
    final last = messages
        .where((m) => m.isSaved && m.senderId != _me)
        .lastOrNull;
    if (last == null || last.seq <= chat.lastReadSeq) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chats.markRead(chat.id, last.seq);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider(widget.chatId));
    final conversation = ref.watch(conversationProvider(widget.chatId));
    if (chat == null || !conversation.hasValue) {
      return Scaffold(
        appBar: chat == null
            ? AppBar()
            : ConversationAppBar(
                chat: chat,
                onMenu: (item) => _onMenu(item, chat),
              ),
        body: switch (conversation) {
          AsyncError(:final error) => ErrorState(
            message: AppException.from(error).message,
            onRetry: () => ref.invalidate(conversationProvider(widget.chatId)),
          ),
          _ => const Center(child: DreamDots()),
        },
      );
    }
    final messages = ref.watch(messagesProvider(widget.chatId));
    final wallpaper = ref.watch(settingsProvider.select((s) => s.wallpaper));
    _read(chat, messages);
    if (_jumpTo case final seq?) {
      _jumpTo = null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _list.currentState?.jumpTo(seq),
      );
    }
    final selected = [
      for (final m in messages)
        if (_selected.contains(m.id)) m,
    ];

    return PopScope(
      canPop: _selected.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear);
      },
      child: Scaffold(
        backgroundColor: wallpaper.color(context),
        appBar: selected.isEmpty
            ? ConversationAppBar(
                chat: chat,
                onMenu: (item) => _onMenu(item, chat),
              )
            : SelectionAppBar(
                count: selected.length,
                onClose: () => setState(_selected.clear),
                onCopy: selected.any((m) => m.text.isNotEmpty)
                    ? () {
                        unawaited(_copy(selected));
                        setState(_selected.clear);
                      }
                    : null,
                onForward: selected.any((m) => m.isDeleted)
                    ? null
                    : () => _forward(selected),
                onDelete: () => _deleteForMe(selected),
              ),
        body: Column(
          children: [
            Expanded(
              child: messages.isEmpty
                  ? EmptyState(
                      size: 140,
                      title: chat.canWrite
                          ? 'Start the conversation'
                          : 'No messages',
                      message: chat.canWrite
                          ? 'Say hello to ${chat.title}.'
                          : 'There is nothing to show here.',
                    )
                  : MessageList(
                      key: _list,
                      chat: chat,
                      messages: messages,
                      openedAt: _openedAt,
                      showPattern: wallpaper.hasPattern,
                      selected: {for (final m in selected) m.id},
                      onSelect: _toggleSelected,
                      onActions: (m) => _showActions(m, chat),
                      onReply: _startReply,
                      onReactions: (m) => _showReactions(m, chat),
                    ),
            ),
            if (chat.canWrite)
              MessageComposer(
                chatId: widget.chatId,
                replyingTo: _replyingTo,
                replyName: _replyingTo?.senderId == _me
                    ? 'yourself'
                    : chat.title,
                editing: _editing,
                onCancelContext: _clearContext,
                onSubmit: _submit,
              )
            else
              const _ReadOnlyBar(),
          ],
        ),
      ),
    );
  }
}

/// Takes the place of the composer after an unfriend or a block.
class _ReadOnlyBar extends StatelessWidget {
  const _ReadOnlyBar();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.theme.scaffoldBackgroundColor,
      border: Border(top: BorderSide(color: context.palette.divider)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Text(
          'You can only write to friends.',
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
      ),
    ),
  );
}
