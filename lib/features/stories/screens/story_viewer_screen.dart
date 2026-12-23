import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../models/story_model.dart';
import '../../../services/mock/sample_users.dart';
import '../../../shared/widgets/dream_dots.dart';
import '../controllers/stories_controller.dart';
import '../widgets/story_player.dart';

/// Pages through people. Each page plays that person's stories.
class StoryViewerScreen extends ConsumerStatefulWidget {
  const StoryViewerScreen({required this.userId, super.key});

  final String userId;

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
    if (widget.userId == SampleUsers.meId) {
      _order = const [SampleUsers.meId];
    } else {
      final others = groups.where(
        (g) => g.userId != SampleUsers.meId && g.stories.isNotEmpty,
      );
      _order = [
        for (final g in others)
          if (!g.isViewed) g.userId,
        for (final g in others)
          if (g.isViewed) g.userId,
      ];
    }
    _page = _order.indexOf(widget.userId).clamp(0, _order.length);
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

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(storiesProvider).value;
    if (groups == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: DreamDots()),
      );
    }
    _prepare(groups);
    final byId = {for (final g in groups) g.userId: g};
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
          key: ValueKey(group.userId),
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
          'No stories here right now',
          style: context.text.titleMedium?.copyWith(color: Colors.white),
        ),
        FilledButton(onPressed: onClose, child: const Text('Close')),
      ],
    ),
  );
}
