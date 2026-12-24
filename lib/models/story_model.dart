import 'package:flutter/foundation.dart';

import 'user_model.dart';

/// Someone who watched a story of mine.
@immutable
class StoryViewer {
  const StoryViewer({
    required this.user,
    required this.viewedAt,
    this.hasLiked = false,
  });

  final UserModel user;
  final DateTime viewedAt;
  final bool hasLiked;
}

@immutable
class StoryModel {
  const StoryModel({
    required this.id,
    required this.userId,
    required this.postedAt,
    this.path,
    this.text = '',
    this.gradient = 0,
    this.isSeen = false,
    this.isLiked = false,
    this.viewers = const [],
  });

  factory StoryModel.fromJson(
    Map<String, dynamic> json, {
    List<StoryViewer> viewers = const [],
  }) => StoryModel(
    id: json['id'] as String,
    userId: json['user_id'] as String,
    postedAt: DateTime.parse(json['created_at'] as String).toLocal(),
    path: json['path'] as String?,
    text: json['content'] as String? ?? '',
    gradient: (json['gradient'] as num? ?? 0).toInt(),
    isSeen: json['seen'] == true,
    isLiked: json['liked'] == true,
    viewers: viewers,
  );

  final String id;
  final String userId;
  final DateTime postedAt;

  /// Where the photo is kept. Null for a text story.
  final String? path;

  /// The caption of a photo story, or the body of a text story.
  final String text;

  /// Index into `AppColors.storyGradients`, used by text stories.
  final int gradient;
  final bool isSeen;
  final bool isLiked;

  /// Known only for my own stories.
  final List<StoryViewer> viewers;

  bool get isPhoto => path != null;

  /// One line for a quote in a chat.
  String get summary => text.isEmpty ? 'Photo' : text;

  /// How long friends see a story.
  static const Duration life = Duration(hours: 24);

  DateTime get endsAt => postedAt.add(life);

  StoryModel copyWith({bool? isSeen, bool? isLiked}) => StoryModel(
    id: id,
    userId: userId,
    postedAt: postedAt,
    path: path,
    text: text,
    gradient: gradient,
    isSeen: isSeen ?? this.isSeen,
    isLiked: isLiked ?? this.isLiked,
    viewers: viewers,
  );
}

/// The story that a message answers.
@immutable
class StoryQuote {
  const StoryQuote(this.story);

  /// Null once the story has ended. Its owner can see it for longer.
  final StoryModel? story;
}

/// All current stories of one person, oldest first.
@immutable
class StoryGroup {
  const StoryGroup({required this.user, required this.stories});

  final UserModel user;
  final List<StoryModel> stories;

  int get seenCount => stories.where((s) => s.isSeen).length;
  bool get isViewed => seenCount == stories.length;
  int get firstUnseen {
    final i = stories.indexWhere((s) => !s.isSeen);
    return i < 0 ? 0 : i;
  }
}
