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
  static const Duration _recheck = Duration(seconds: 5);

  /// Watched here, perhaps before the server knows.
  final Set<String> _seen = {};

  /// Watched, but the server did not confirm it yet.
  final Set<String> _unsaved = {};
  Timer? _again;
  bool _isSaving = false;
  Timer? _timer;
  Timer? _end;
  int _asked = 0;

  StoryRepository get _stories => ref.read(storyRepositoryProvider);

  @override
  Future<List<StoryGroup>> build() async {
    _asked++;
    _seen.clear();
    _unsaved.clear();
    final userId = ref.watch(userIdProvider);
    if (userId == null) return const [];
    final repository = ref.watch(storyRepositoryProvider);
    final changes = repository.changes(userId).listen((_) {
      _timer ??= Timer(_settle, () {
        _timer = null;
        // Also after the connection came back.
        unawaited(_saveViews());
        unawaited(refresh());
      });
    });
    ref.onDispose(() {
      _again?.cancel();
      _end?.cancel();
      _timer?.cancel();
      _timer = null;
      unawaited(changes.cancel());
    });
    final groups = await repository.fetchAll();
    if (ref.mounted) _awaitEnd(groups);
    return groups;
  }

  /// Asks the server again when the next story ends, because the clock of a
  /// phone can be wrong. Without a connection, the clock has to do.
  void _awaitEnd(List<StoryGroup> groups) {
    _end?.cancel();
    final ends = [
      for (final group in groups)
        for (final story in group.stories) story.endsAt,
    ];
    if (ends.isEmpty) return;
    final wait = ends
        .reduce((a, b) => a.isBefore(b) ? a : b)
        .difference(DateTime.now());
    _end = Timer(wait < _recheck ? _recheck : wait, () async {
      if (await refresh() || !ref.mounted) return;
      final now = DateTime.now();
      final left = [
        for (final group in state.value ?? const <StoryGroup>[])
          if (group.stories.any((s) => s.endsAt.isAfter(now)))
            StoryGroup(
              user: group.user,
              stories: [
                for (final s in group.stories)
                  if (s.endsAt.isAfter(now)) s,
              ],
            ),
      ];
      state = AsyncData(left);
      _awaitEnd(left);
    });
  }

  /// Reloads quietly. If that fails, what is already there stays, and the
  /// answer is false.
  Future<bool> refresh() async {
    final asked = ++_asked;
    try {
      final fresh = await _stories.fetchAll();
      if (!ref.mounted || asked != _asked) return true;
      _awaitEnd(fresh);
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
      return true;
    } on AppException catch (error) {
      debugPrint('Stories not reloaded: ${error.type.name}');
      return false;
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
    _unsaved.add(storyId);
    await _saveViews();
  }

  /// Tries until the server knows, so the owner sees everyone who watched.
  Future<void> _saveViews() async {
    if (_isSaving) return;
    _isSaving = true;
    _again?.cancel();
    try {
      while (_unsaved.isNotEmpty) {
        final storyId = _unsaved.first;
        try {
          await _stories.markSeen(storyId);
        } on AppException catch (error) {
          debugPrint('Story view not saved: ${error.type.name}');
          if (!ref.mounted) return;
          if (error.isTemporary) {
            _again = Timer(const Duration(seconds: 5), _saveViews);
            return;
          }
        }
        _unsaved.remove(storyId);
        if (!ref.mounted) return;
      }
    } finally {
      _isSaving = false;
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
