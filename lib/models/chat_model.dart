import 'package:flutter/foundation.dart';

@immutable
class ChatModel {
  const ChatModel({
    required this.id,
    required this.title,
    required this.avatar,
    required this.memberIds,
    this.isGroup = false,
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.unreadCount = 0,
  });

  final String id;
  final String title;
  final String avatar;

  /// Everyone except the current user.
  final List<String> memberIds;
  final bool isGroup;
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final int unreadCount;

  ChatModel copyWith({
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
    int? unreadCount,
  }) => ChatModel(
    id: id,
    title: title,
    avatar: avatar,
    memberIds: memberIds,
    isGroup: isGroup,
    isPinned: isPinned ?? this.isPinned,
    isMuted: isMuted ?? this.isMuted,
    isArchived: isArchived ?? this.isArchived,
    unreadCount: unreadCount ?? this.unreadCount,
  );
}
