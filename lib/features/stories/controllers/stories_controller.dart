import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exceptions.dart';
import '../../../models/story_model.dart';
import '../../authentication/providers/auth_provider.dart';
import '../data/story_repository.dart';

final storiesProvider =
    AsyncNotifierProvider<StoriesController, List<StoryGroup>>(
      StoriesController.new,
      retry: (_, _) => null,
    );

/// A story opened from a chat. It may have left the list: its owner can still
/// look at it after it ended.
final oneStoryProvider = FutureProvider.autoDispose.family<StoryGroup?, String>(
  (ref, storyId) {
    if (ref.watch(userIdProvider) == null) return null;
    return ref.watch(storyRepositoryProvider).fetch(storyId);
  },
  retry: (_, _) => null,
);

class StoriesController extends AsyncNotifier<List<StoryGroup>> {
  /// One action can send several signals. They lead to one request.
  static const Duration _settle = Duration(milliseconds: 200);

  /// Watched here, perhaps before the server knows.
  final Set<String> _seen = {};
  Timer? _timer;
  int _asked = 0;

  StoryRepository get _stories => ref.read(storyRepositoryProvider);

  @override
  Future<List<StoryGroup>> build() async {
    _asked++;
    _seen.clear();
    final userId = ref.watch(userIdProvider);
    if (userId == null) return const [];
    final repository = ref.watch(storyRepositoryProvider);
    final changes = repository.changes(userId).listen((_) {
      _timer ??= Timer(_settle, () {
        _timer = null;
        unawaited(refresh());
      });
    });
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
      unawaited(changes.cancel());
    });
    return repository.fetchAll();
  }

  /// Reloads quietly. If that fails, what is already there stays.
  Future<void> refresh() async {
    final asked = ++_asked;
    try {
      final fresh = await _stories.fetchAll();
      if (!ref.mounted || asked != _asked) return;
      state = AsyncData([
        for (final group in fresh)
          StoryGroup(
            user: group.user,
            stories: [
              for (final s in group.stories)
                _seen.contains(s.id) ? s.copyWith(isSeen: true) : s,
            ],
          ),
      ]);
    } on AppException catch (error) {
      debugPrint('Stories not reloaded: ${error.type.name}');
    }
  }

  void _change(String storyId, StoryModel Function(StoryModel story) change) {
    final groups = state.value;
    if (groups == null) return;
    state = AsyncData([
      for (final g in groups)
        StoryGroup(
          user: g.user,
          stories: [for (final s in g.stories) s.id == storyId ? change(s) : s],
        ),
    ]);
  }

  Future<void> markSeen(String storyId) async {
    _seen.add(storyId);
    _change(storyId, (s) => s.copyWith(isSeen: true));
    try {
      await _stories.markSeen(storyId);
    } on AppException catch (error) {
      debugPrint('Story view not saved: ${error.type.name}');
    }
  }

  /// Shows the like at once and takes it back when saving fails.
  Future<void> toggleLike(StoryModel story) async {
    final liked = !story.isLiked;
    _change(story.id, (s) => s.copyWith(isLiked: liked));
    try {
      await _stories.like(story.id, liked: liked);
    } on AppException {
      if (ref.mounted) {
        _change(story.id, (s) => s.copyWith(isLiked: !liked));
      }
      rethrow;
    }
  }

  /// [id] stays the same when someone tries again, so nothing appears twice.
  Future<void> share(
    String id, {
    String text = '',
    int gradient = 0,
    Uint8List? photo,
  }) async {
    final userId = ref.read(userIdProvider);
    if (userId == null) throw const AppException(AppErrorType.sessionExpired);
    await _stories.post(
      id,
      userId: userId,
      text: text,
      gradient: gradient,
      photo: photo,
    );
    if (ref.mounted) await refresh();
  }

  Future<void> remove(StoryModel story) async {
    await _stories.remove(story);
    if (ref.mounted) await refresh();
  }
}
