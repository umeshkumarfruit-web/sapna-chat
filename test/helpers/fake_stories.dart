import 'dart:async';
import 'dart:typed_data';

import 'package:sapna_chat/core/errors/app_exceptions.dart';
import 'package:sapna_chat/features/stories/data/story_repository.dart';
import 'package:sapna_chat/models/story_model.dart';

import 'fake_people.dart';

/// Stories as 'u1' gets them from the server. `supabase/tests` checks who may
/// see what.
class FakeStories implements StoryRepository {
  FakeStories(this.people);

  /// 'u1' has one story that Naina liked. Naina has two.
  factory FakeStories.sample(FakePeople people) {
    final now = DateTime.now();
    StoryModel words(String id, String userId, String text, int minutes) =>
        StoryModel(
          id: id,
          userId: userId,
          text: text,
          postedAt: now.subtract(Duration(minutes: minutes)),
          isSeen: userId == 'u1',
          viewers: [
            if (userId == 'u1')
              StoryViewer(
                user: people.users['p-naina']!,
                viewedAt: now,
                hasLiked: true,
              ),
          ],
        );
    if (!people.users.containsKey('p-naina')) return FakeStories(people);
    return FakeStories(people)
      ..stories.addAll([
        words('s-mine', 'u1', 'Third cup. No regrets.', 130),
        words('s-kites', 'p-naina', 'Rooftop season is here', 44),
        words('s-count', 'p-naina', 'Seven kites flown', 38),
      ]);
  }

  final FakePeople people;
  final List<StoryModel> stories = [];

  /// Ended, but still open to 'u1'.
  final List<StoryModel> ended = [];
  final List<String> log = [];
  final changed = StreamController<void>.broadcast();
  AppErrorType? failure;

  Future<T> _call<T>(T Function() answer) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (failure case final type?) throw AppException(type);
    return answer();
  }

  void _replace(String id, StoryModel Function(StoryModel story) change) {
    final i = stories.indexWhere((s) => s.id == id);
    if (i < 0) throw const AppException(AppErrorType.storyUnavailable);
    stories[i] = change(stories[i]);
  }

  @override
  Future<List<StoryGroup>> fetchAll() => _call(
    () => [
      for (final id in {for (final s in stories) s.userId})
        StoryGroup(
          user: people.users[id]!,
          stories: [
            for (final s in stories)
              if (s.userId == id) s,
          ],
        ),
    ],
  );

  @override
  Future<StoryGroup?> fetch(String storyId) => _call(() {
    final story = [
      ...stories,
      ...ended,
    ].where((s) => s.id == storyId).firstOrNull;
    return story == null
        ? null
        : StoryGroup(user: people.users[story.userId]!, stories: [story]);
  });

  @override
  Future<void> post(
    String id, {
    required String userId,
    String text = '',
    int gradient = 0,
    Uint8List? photo,
  }) => _call(() {
    log.add('post $id');
    stories.add(
      StoryModel(
        id: id,
        userId: userId,
        postedAt: DateTime.now(),
        text: text,
        gradient: gradient,
        path: photo == null ? null : '$userId/$id.png',
        isSeen: true,
      ),
    );
  });

  @override
  Future<void> remove(StoryModel story) =>
      _call(() => stories.removeWhere((s) => s.id == story.id));

  @override
  Future<void> markSeen(String storyId) => _call(() {
    log.add('seen $storyId');
    _replace(storyId, (s) => s.copyWith(isSeen: true));
  });

  @override
  Future<void> like(String storyId, {required bool liked}) => _call(() {
    log.add('like $storyId $liked');
    _replace(storyId, (s) => s.copyWith(isLiked: liked));
  });

  @override
  Future<String> link(String path) async =>
      throw const AppException(AppErrorType.network);

  @override
  Stream<void> changes(String userId) => changed.stream;
}
