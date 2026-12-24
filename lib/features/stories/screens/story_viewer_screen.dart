import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/story_model.dart';
import '../../../shared/widgets/dream_dots.dart';
import '../../authentication/providers/auth_provider.dart';
import '../controllers/stories_controller.dart';
import '../widgets/story_player.dart';

/// Pages through people. Each page plays that person's stories.
class StoryViewerScreen extends ConsumerStatefulWidget {
  const StoryViewerScreen({required this.userId, this.storyId, super.key});

  final String userId;

  /// Set when a chat leads here: only this story is shown.
  final String? storyId;

  @override
  ConsumerState<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends ConsumerState<StoryViewerScreen> {
  PageController? _pages;
  List<String> _order = const [];
  int _page = 0;

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  /// Fixes the order once, so watching a story does not reshuffle the pages.
  void _prepare(List<StoryGroup> groups) {
    if (_pages != null) return;
    final me = ref.read(userIdProvider);
    if (widget.storyId != null || widget.userId == me) {
      _order = [widget.userId];
    } else {
      final others = groups.where(
        (g) => g.user.id != me && g.stories.isNotEmpty,
      );
      _order = [
        for (final g in others)
          if (!g.isViewed) g.user.id,
        for (final g in others)
          if (g.isViewed) g.user.id,
      ];
    }
    // Someone whose stories have ended still gets a page that says so.
    if (!_order.contains(widget.userId)) _order = [widget.userId];
    _page = _order.indexOf(widget.userId);
    _pages = PageController(initialPage: _page);
  }

  void _close() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.updates);

  void _move(int by) {
    final next = _page + by;
    if (next < 0) return;
    if (next >= _order.length) {
      _close();
      return;
    }
    _pages?.animateToPage(
      next,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// Null while loading. Empty when there is nothing to show.
  List<StoryGroup>? _groups() {
    final stories = ref.watch(storiesProvider);
    final all = stories.value ?? (stories.hasError ? const [] : null);
    final storyId = widget.storyId;
    if (all == null || storyId == null) return all;
    for (final group in all) {
      for (final story in group.stories) {
        if (story.id == storyId) {
          return [
            StoryGroup(user: group.user, stories: [story]),
          ];
        }
      }
    }
    final one = ref.watch(oneStoryProvider(storyId));
    if (one.isLoading) return null;
    return [?one.value];
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups();
    if (groups == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: DreamDots()),
      );
    }
    _prepare(groups);
    final byId = {for (final g in groups) g.user.id: g};
    final viewer = PageView.builder(
      controller: _pages,
      itemCount: _order.length,
      onPageChanged: (i) => setState(() => _page = i),
      itemBuilder: (_, i) {
        final group = byId[_order[i]];
        if (group == null || group.stories.isEmpty) {
          return _NoStories(onClose: _close);
        }
        return StoryPlayer(
          key: ValueKey(group.user.id),
          group: group,
          isActive: i == _page,
          onClose: _close,
          onNextPerson: () => _move(1),
          onPreviousPerson: () => _move(-1),
        );
      },
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF120E0C),
        body: context.isCompact
            ? viewer
            : Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: viewer,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _NoStories extends StatelessWidget {
  const _NoStories({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [
        Text(
          'This story has ended',
          style: context.text.titleMedium?.copyWith(color: Colors.white),
        ),
        FilledButton(onPressed: onClose, child: const Text('Close')),
      ],
    ),
  );
}
