import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/story_model.dart';
import '../../../providers/app_providers.dart';
import '../../../services/mock/sample_users.dart';

final storiesProvider =
    AsyncNotifierProvider<StoriesController, List<StoryGroup>>(
      StoriesController.new,
    );

/// Stories in memory. Posting adds to this device's preview only.
class StoriesController extends AsyncNotifier<List<StoryGroup>> {
  int _nextId = 0;

  @override
  Future<List<StoryGroup>> build() =>
      ref.watch(storyRepositoryProvider).fetchStories();

  void _change(
    String userId,
    List<StoryModel> Function(List<StoryModel> stories) change,
  ) {
    final groups = state.value;
    if (groups == null) return;
    state = AsyncData([
      for (final g in groups)
        g.userId == userId
            ? StoryGroup(userId: userId, stories: change(g.stories))
            : g,
    ]);
  }

  void _changeStory(
    String userId,
    String storyId,
    StoryModel Function(StoryModel story) change,
  ) => _change(
    userId,
    (list) => [for (final s in list) s.id == storyId ? change(s) : s],
  );

  void markSeen(String userId, String storyId) =>
      _changeStory(userId, storyId, (s) => s.copyWith(isSeen: true));

  void toggleLike(String userId, String storyId) =>
      _changeStory(userId, storyId, (s) => s.copyWith(isLiked: !s.isLiked));

  void addText(String text, int gradient) => _add(
    StoryModel(
      id: '',
      postedAt: DateTime.now(),
      text: text,
      gradient: gradient,
    ),
  );

  void addPhoto(Uint8List bytes, String caption) => _add(
    StoryModel(
      id: '',
      postedAt: DateTime.now(),
      imageBytes: bytes,
      text: caption,
    ),
  );

  void _add(StoryModel draft) {
    final story = StoryModel(
      id: 'mine${_nextId++}',
      postedAt: draft.postedAt,
      imageBytes: draft.imageBytes,
      text: draft.text,
      gradient: draft.gradient,
      isSeen: true,
    );
    _change(SampleUsers.meId, (list) => [...list, story]);
  }

  void remove(String storyId) => _change(
    SampleUsers.meId,
    (list) => [
      for (final s in list)
        if (s.id != storyId) s,
    ],
  );
}
