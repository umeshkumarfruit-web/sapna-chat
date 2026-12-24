import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../core/helpers/date_labels.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/chat_model.dart';
import '../../../models/message_model.dart';
import '../../../shared/widgets/fade_slide_in.dart';
import '../../../shared/widgets/starfield.dart';
import '../../authentication/providers/auth_provider.dart';
import '../controllers/conversation_controller.dart';
import 'message_bubble.dart';
import 'swipe_to_reply.dart';

/// The messages, newest at the bottom.
///
/// The list grows in both directions from one fixed message, the pivot. While
/// someone reads older messages, new ones are added below the pivot, so what
/// they read stays where it is. Jumping to a message makes it the pivot.
class MessageList extends ConsumerStatefulWidget {
  const MessageList({
    required this.chat,
    required this.messages,
    required this.openedAt,
    required this.showPattern,
    required this.selected,
    required this.onSelect,
    required this.onActions,
    required this.onReply,
    required this.onReactions,
    super.key,
  });

  final ChatModel chat;
  final List<MessageModel> messages;
  final DateTime openedAt;
  final bool showPattern;

  /// Ids of the chosen messages. Taps choose while this is not empty.
  final Set<String> selected;
  final ValueChanged<MessageModel> onSelect;
  final ValueChanged<MessageModel> onActions;
  final ValueChanged<MessageModel> onReply;
  final ValueChanged<MessageModel> onReactions;

  @override
  ConsumerState<MessageList> createState() => MessageListState();
}

class MessageListState extends ConsumerState<MessageList> {
  static const _centerKey = ValueKey('pivot');
  static const double _bottomSpace = 14;
  final _scroll = ScrollController(initialScrollOffset: -_bottomSpace);

  /// Null while the newest message is in view.
  String? _pivotId;
  String? _highlightedId;
  Timer? _highlight;
  bool _isAway = false;
  int _newBelow = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _highlight?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  bool get _isAtBottom =>
      !_scroll.hasClients ||
      _scroll.position.pixels <= _scroll.position.minScrollExtent + 60;

  @override
  void didUpdateWidget(MessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.messages.lastOrNull;
    final now = widget.messages.lastOrNull;
    if (before == null || now == null || before.id == now.id) return;
    final me = ref.read(userIdProvider);
    if (now.senderId == me && !now.isSaved) {
      // I wrote something: go and see it.
      _toBottom();
    } else if (_isAtBottom) {
      if (_pivotId != null) _toBottom();
    } else {
      _pivotId ??= before.id;
      final seen =
          oldWidget.messages.where((m) => m.isSaved).lastOrNull?.seq ?? 0;
      _newBelow += widget.messages
          .where((m) => m.seq > seen && m.senderId != me)
          .length;
    }
  }

  void _toBottom() {
    _pivotId = null;
    _newBelow = 0;
    if (_scroll.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.minScrollExtent);
        }
      });
    }
  }

  void _onScroll() {
    final position = _scroll.position;
    if (position.pixels > position.maxScrollExtent - 600) {
      unawaited(_loadOlder());
    }
    final isAway = position.pixels > position.minScrollExtent + 400;
    if (isAway != _isAway || (_newBelow > 0 && _isAtBottom)) {
      setState(() {
        _isAway = isAway;
        if (_isAtBottom) _newBelow = 0;
      });
    }
  }

  Future<void> _loadOlder() async {
    try {
      await ref.read(conversationProvider(widget.chat.id).notifier).loadOlder();
    } on AppException {
      // The next scroll asks again.
    }
  }

  /// Shows one message in the middle of the screen and marks it for a moment.
  Future<void> jumpTo(int seq) async {
    var isThere = false;
    try {
      isThere = await ref
          .read(conversationProvider(widget.chat.id).notifier)
          .loadUntil(seq);
    } on AppException catch (error) {
      if (mounted) AppFeedback.show(context, error.message);
      return;
    }
    if (!mounted) return;
    // The provider, because this widget gets loaded pages one frame later.
    final target = ref
        .read(messagesProvider(widget.chat.id))
        .where((m) => m.seq == seq)
        .firstOrNull;
    if (!isThere || target == null) {
      AppFeedback.show(context, 'This message is no longer available.');
      return;
    }
    setState(() {
      _pivotId = target.id;
      _highlightedId = target.id;
    });
    _highlight?.cancel();
    _highlight = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _highlightedId = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        (-position.viewportDimension * 0.4).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    });
  }

  Future<void> _jumpToReply(ReplyPreview reply) async {
    final loaded = widget.messages.where((m) => m.id == reply.id).firstOrNull;
    if (loaded != null) return jumpTo(loaded.seq);
    // Older than what is here: load page by page until it appears.
    final controller = ref.read(conversationProvider(widget.chat.id).notifier);
    try {
      while (mounted &&
          (ref.read(conversationProvider(widget.chat.id)).value?.hasOlder ??
              false)) {
        await controller.loadOlder(limit: 200);
        final found = ref
            .read(messagesProvider(widget.chat.id))
            .where((m) => m.id == reply.id)
            .firstOrNull;
        if (found != null) return await jumpTo(found.seq);
      }
    } on AppException catch (error) {
      if (mounted) AppFeedback.show(context, error.message);
      return;
    }
    if (mounted) {
      AppFeedback.show(context, 'This message is no longer available.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final conversation = ref.watch(conversationProvider(widget.chat.id)).value;
    final found = _pivotId == null
        ? -1
        : messages.indexWhere((m) => m.id == _pivotId);
    final pivot = found < 0 ? messages.length - 1 : found;
    final me = ref.watch(userIdProvider);
    final firstUnread = messages.indexWhere(
      (m) =>
          m.isSaved &&
          m.senderId != me &&
          m.seq > (conversation?.readUpTo ?? 0) &&
          !m.sentAt.isAfter(widget.openedAt),
    );
    final positions = {for (final (i, m) in messages.indexed) m.id: i};

    int? indexOf(Key key) => positions[(key as ValueKey<String>).value];

    final list = CustomScrollView(
      controller: _scroll,
      reverse: true,
      center: _centerKey,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, _bottomSpace),
          sliver: SliverList.builder(
            itemCount: messages.length - 1 - pivot,
            findChildIndexCallback: (key) {
              final i = indexOf(key);
              return i == null || i <= pivot ? null : i - pivot - 1;
            },
            itemBuilder: (_, i) => _item(pivot + 1 + i, firstUnread, me),
          ),
        ),
        SliverPadding(
          key: _centerKey,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverList.builder(
            itemCount: pivot + 1,
            findChildIndexCallback: (key) {
              final i = indexOf(key);
              return i == null || i > pivot ? null : pivot - i;
            },
            itemBuilder: (_, i) => _item(pivot - i, firstUnread, me),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 56,
            child: conversation?.isLoadingOlder ?? false
                ? const Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        semanticsLabel: 'Loading older messages',
                      ),
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
    return Stack(
      children: [
        Positioned.fill(
          child: widget.showPattern ? Starfield(child: list) : list,
        ),
        if (_isAway || _newBelow > 0)
          Positioned(
            right: 14,
            bottom: 14,
            child: Badge(
              isLabelVisible: _newBelow > 0,
              label: Text('$_newBelow'),
              child: IconButton.filled(
                tooltip: 'Go to the newest message',
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                onPressed: () => setState(_toBottom),
              ),
            ),
          ),
      ],
    );
  }

  Widget _item(int i, int firstUnread, String? me) {
    final message = widget.messages[i];
    final previous = i == 0 ? null : widget.messages[i - 1];
    final newDay =
        previous == null ||
        DateLabels.day(previous.sentAt) != DateLabels.day(message.sentAt);
    final startsGroup =
        newDay || i == firstUnread || previous.senderId != message.senderId;
    final isMine = message.senderId == me;
    final isSelecting = widget.selected.isNotEmpty;
    final isSelected = widget.selected.contains(message.id);
    var reply = message.reply;
    if (reply != null &&
        widget.messages.any((m) => m.id == reply!.id && m.isDeleted)) {
      reply = ReplyPreview(id: reply.id, isAvailable: false);
    }
    final bubble = MessageBubble(
      message: message,
      status: widget.chat.statusOf(message),
      isMine: isMine,
      startsGroup: startsGroup,
      isHighlighted: message.id == _highlightedId,
      reply: reply,
      replyName: reply == null || !reply.isAvailable
          ? 'Original message'
          : reply.senderId == me
          ? 'You'
          : widget.chat.title,
      onReplyTap: isSelecting || reply == null || !reply.isAvailable
          ? null
          : () => _jumpToReply(message.reply!),
      storyTitle: isMine ? "${widget.chat.title}'s story" : 'Your story',
      onStoryTap: switch (message.storyReply?.story) {
        final story? when !isSelecting => () => unawaited(
          context.push(AppRoutes.story(story.userId, story: story.id)),
        ),
        _ => null,
      },
      onTap: isSelecting
          ? () => widget.onSelect(message)
          : message.hasFailed
          ? () => widget.onActions(message)
          : null,
      onActions: () =>
          isSelecting ? widget.onSelect(message) : widget.onActions(message),
      onReactions: () =>
          isSelecting ? widget.onSelect(message) : widget.onReactions(message),
    );
    return Column(
      key: ValueKey(message.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (newDay) _Separator(DateLabels.day(message.sentAt)),
        if (i == firstUnread) const _Separator('Unread messages', isLoud: true),
        Padding(
          padding: EdgeInsets.only(top: startsGroup ? 10 : 3),
          child: FadeSlideIn(
            enabled: message.sentAt.isAfter(widget.openedAt),
            offset: const Offset(0, 22),
            child: ColoredBox(
              color: isSelected
                  ? context.colors.primary.withValues(alpha: 0.16)
                  : Colors.transparent,
              child: SwipeToReply(
                enabled:
                    !isSelecting &&
                    widget.chat.canWrite &&
                    message.isSaved &&
                    !message.isDeleted,
                onReply: () => widget.onReply(message),
                child: bubble,
              ),
            ),
          ),
        ),
        if (message.hasFailed)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              '${message.failure ?? 'Not sent.'} Tap the message for options.',
              textAlign: TextAlign.end,
              style: context.text.labelSmall?.copyWith(
                color: context.colors.error,
              ),
            ),
          ),
      ],
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator(this.label, {this.isLoud = false});

  final String label;
  final bool isLoud;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(
        color: isLoud ? context.palette.tint : context.palette.receivedBubble,
        shape: StadiumBorder(side: BorderSide(color: context.palette.divider)),
      ),
      child: Text(
        label,
        style: context.text.labelSmall?.copyWith(
          color: isLoud ? context.palette.accentText : null,
        ),
      ),
    ),
  );
}
