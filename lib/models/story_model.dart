import 'package:flutter/foundation.dart';

@immutable
class StoryModel {
  const StoryModel({
    required this.id,
    required this.postedAt,
    this.imageAsset,
    this.imageBytes,
    this.text = '',
    this.gradient = 0,
    this.isSeen = false,
    this.isLiked = false,
    this.viewerIds = const [],
  });

  final String id;
  final DateTime postedAt;
  final String? imageAsset;
  final Uint8List? imageBytes;

  /// The caption of a photo story, or the body of a text story.
  final String text;

  /// Index into `AppColors.storyGradients`, used by text stories.
  final int gradient;
  final bool isSeen;
  final bool isLiked;
  final List<String> viewerIds;

  bool get isPhoto => imageAsset != null || imageBytes != null;

  StoryModel copyWith({bool? isSeen, bool? isLiked}) => StoryModel(
    id: id,
    postedAt: postedAt,
    imageAsset: imageAsset,
    imageBytes: imageBytes,
    text: text,
    gradient: gradient,
    isSeen: isSeen ?? this.isSeen,
    isLiked: isLiked ?? this.isLiked,
    viewerIds: viewerIds,
  );
}

/// All current stories of one person, oldest first.
@immutable
class StoryGroup {
  const StoryGroup({required this.userId, required this.stories});

  final String userId;
  final List<StoryModel> stories;

  int get seenCount => stories.where((s) => s.isSeen).length;
  bool get isViewed => seenCount == stories.length;
  int get firstUnseen {
    final i = stories.indexWhere((s) => !s.isSeen);
    return i < 0 ? 0 : i;
  }
}
