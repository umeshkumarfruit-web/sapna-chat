import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../core/helpers/app_feedback.dart';
import '../../../models/story_model.dart';
import '../../../shared/components/action_sheet.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../chats/controllers/chats_controller.dart';
import '../../messages/controllers/outbox_controller.dart';
import '../controllers/stories_controller.dart';
import '../data/story_repository.dart';
import 'story_canvas.dart';
import 'story_footer.dart';
import 'story_header.dart';
import 'viewers_sheet.dart';

enum _StoryMenu { mute, report, delete }

/// Plays one person's stories. Tap the sides to move, hold to pause.
class StoryPlayer extends ConsumerStatefulWidget {
  const StoryPlayer({
    required this.group,
    required this.isActive,
    required this.onClose,
    required this.onNextPerson,
    required this.onPreviousPerson,
    super.key,
  });

  final StoryGroup group;
  final bool isActive;
  final VoidCallback onClose;
  final VoidCallback onNextPerson;
  final VoidCallback onPreviousPerson;

  @override
  ConsumerState<StoryPlayer> createState() => _StoryPlayerState();
}

class _StoryPlayerState extends ConsumerState<StoryPlayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress =
      AnimationController(
        vsync: this,
        duration: const Duration(seconds: 5),
        // Reduced motion must not shorten the reading time.
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
  final _keys = FocusNode();
  final _replyFocus = FocusNode();
  late int _index = widget.group.firstUnseen;

  /// A sheet is open.
  bool _isPaused = false;

  bool get _isMine => widget.group.user.id == ref.read(userIdProvider);
  StoryModel get _story =>
      widget.group.stories[_index.clamp(0, widget.group.stories.length - 1)];

  @override
  void initState() {
    super.initState();
    _replyFocus.addListener(
      () => _replyFocus.hasFocus ? _progress.stop() : _resume(),
    );
    if (widget.isActive) _play();
  }

  @override
  void didUpdateWidget(StoryPlayer old) {
    super.didUpdateWidget(old);
    if (widget.isActive && !old.isActive) _play();
    if (!widget.isActive && old.isActive) _progress.stop();
  }

  @override
  void dispose() {
    _progress.dispose();
    _keys.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  void _play() {
    final story = _story;
    _progress.value = 0;
    if (story.isPhoto) {
      unawaited(_playWhenLoaded(story));
    } else {
      _progress.forward();
    }
    if (story.isSeen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(storiesProvider.notifier).markSeen(story.id));
    });
  }

  /// The time starts when there is something to look at.
  Future<void> _playWhenLoaded(StoryModel story) async {
    final path = story.path!;
    try {
      final link = await ref.read(storyLinkProvider(path).future);
      if (!mounted) return;
      await precacheImage(
        CachedNetworkImageProvider(link, cacheKey: path),
        context,
        onError: (_, _) {},
      );
    } on AppException {
      // The canvas shows that the photo is missing. The story goes on.
    }
    if (!mounted || _story.id != story.id || _replyFocus.hasFocus) return;
    if (widget.isActive && !_isPaused) unawaited(_progress.forward());
  }

  void _resume() {
    if (mounted && widget.isActive) _progress.forward();
  }

  void _next() {
    if (_index < widget.group.stories.length - 1) {
      setState(() => _index++);
      _play();
    } else {
      widget.onNextPerson();
    }
  }

  void _previous() {
    if (_index > 0) {
      setState(() => _index--);
      _play();
    } else {
      _progress.forward(from: 0);
      widget.onPreviousPerson();
    }
  }

  void _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || _replyFocus.hasFocus) return;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        _next();
      case LogicalKeyboardKey.arrowLeft:
        _previous();
      case LogicalKeyboardKey.escape:
        widget.onClose();
      case LogicalKeyboardKey.space:
        _progress.isAnimating ? _progress.stop() : _resume();
    }
  }

  Future<void> _paused(Future<void> Function() action) async {
    _isPaused = true;
    _progress.stop();
    await action();
    _isPaused = false;
    _resume();
  }

  /// Runs [action] and says why when it does not work.
  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } on AppException catch (error) {
      if (mounted) AppFeedback.show(context, error.message);
    }
  }

  /// The answer becomes a message in the chat with the owner of the story.
  Future<void> _sendReply(String text) => _try(() async {
    final story = _story;
    final user = widget.group.user;
    final chat = await ref.read(chatsProvider.notifier).open(user.id);
    if (!mounted) return;
    ref.read(outboxProvider.notifier).sendText(chat.id, text, story: story);
    AppFeedback.show(context, 'Your reply is in the chat with ${user.name}.');
  });

  Future<void> _showMenu() => _paused(() async {
    final choice = await showActionSheet<_StoryMenu>(
      context,
      actions: _isMine
          ? const [
              SheetAction(
                icon: Icons.delete_outline_rounded,
                label: 'Delete story',
                value: _StoryMenu.delete,
                isDestructive: true,
              ),
            ]
          : const [
              SheetAction(
                icon: Icons.volume_off_outlined,
                label: 'Mute stories',
                value: _StoryMenu.mute,
              ),
              SheetAction(
                icon: Icons.flag_outlined,
                label: 'Report',
                value: _StoryMenu.report,
              ),
            ],
    );
    if (!mounted) return;
    switch (choice) {
      case _StoryMenu.delete:
        final story = _story;
        final wasLast = widget.group.stories.length == 1;
        await _try(() async {
          await ref.read(storiesProvider.notifier).remove(story);
          if (!mounted) return;
          if (wasLast) {
            widget.onClose();
          } else {
            if (_index > 0) setState(() => _index--);
            _play();
          }
        });
      case _StoryMenu.mute:
        AppFeedback.comingLater(context, 'Muting stories');
      case _StoryMenu.report:
        AppFeedback.comingLater(context, 'Reporting');
      case null:
    }
  });

  @override
  Widget build(BuildContext context) {
    final story = _story;
    final user = widget.group.user;
    return KeyboardListener(
      focusNode: _keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: StoryCanvas(key: ValueKey(story.id), story: story),
          ),
          const _Scrim(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPressStart: (_) => _progress.stop(),
            onLongPressEnd: (_) => _resume(),
            onTapUp: (details) {
              if (_replyFocus.hasFocus) {
                _replyFocus.unfocus();
                return;
              }
              final width = context.size?.width ?? 1;
              details.localPosition.dx < width * 0.32 ? _previous() : _next();
            },
          ),
          SafeArea(
            child: Column(
              children: [
                StoryHeader(
                  user: user,
                  isMine: _isMine,
                  postedAt: story.postedAt,
                  count: widget.group.stories.length,
                  index: _index,
                  progress: _progress,
                  onClose: widget.onClose,
                  onMore: _showMenu,
                ),
                const Spacer(),
                StoryFooter(
                  story: story,
                  isMine: _isMine,
                  userName: user.firstName,
                  replyFocus: _replyFocus,
                  onReply: _sendReply,
                  onLike: () => _try(
                    () => ref.read(storiesProvider.notifier).toggleLike(story),
                  ),
                  onViewers: () =>
                      _paused(() => showViewersSheet(context, story.viewers)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Darkens the top and bottom so white text stays readable on any photo.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.2, 0.66, 1],
          colors: [
            Color(0x99000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0xB3000000),
          ],
        ),
      ),
    ),
  );
}
