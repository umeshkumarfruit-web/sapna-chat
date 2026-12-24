import 'package:flutter/foundation.dart';

import 'contact_model.dart';
import 'message_model.dart';
import 'user_model.dart';

/// A one-to-one conversation as the signed-in person sees it.
@immutable
class ChatModel {
  const ChatModel({
    required this.id,
    required this.peer,
    required this.updatedAt,
    this.version = 0,
    this.canSeePresence = false,
    this.canWrite = true,
    this.isListed = true,
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.unreadCount = 0,
    this.lastReadSeq = 0,
    this.clearedSeq = 0,
    this.peerDeliveredSeq = 0,
    this.peerReadSeq = 0,
    this.lastMessage,
  });

  final String id;
  final UserModel peer;

  /// When the last message arrived.
  final DateTime updatedAt;

  /// Grows with every change to a message.
  final int version;
  final bool canSeePresence;

  /// False after an unfriend or a block. The history stays readable.
  final bool canWrite;

  /// False after "Delete chat", until the next message.
  final bool isListed;
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final int unreadCount;
  final int lastReadSeq;

  /// Messages up to here were cleared by the signed-in person.
  final int clearedSeq;
  final int peerDeliveredSeq;

  /// Stays behind when either person has read receipts off.
  final int peerReadSeq;
  final MessageModel? lastMessage;

  String get title => peer.name.isEmpty ? 'Unavailable account' : peer.name;

  /// The peer in the shape that the presence widgets take.
  ContactModel get contact => ContactModel(
    user: peer,
    status: ContactStatus.friend,
    canSeePresence: canSeePresence,
  );

  /// What the ticks beside my [message] may say.
  MessageStatus statusOf(MessageModel message) {
    if (message.hasFailed) return MessageStatus.failed;
    if (!message.isSaved) return MessageStatus.sending;
    if (message.seq <= peerReadSeq) return MessageStatus.read;
    if (message.seq <= peerDeliveredSeq) return MessageStatus.delivered;
    return MessageStatus.sent;
  }

  ChatModel copyWith({
    bool? isListed,
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
    int? unreadCount,
    int? lastReadSeq,
    int? clearedSeq,
    DateTime? updatedAt,
    MessageModel? Function()? lastMessage,
  }) => ChatModel(
    id: id,
    peer: peer,
    updatedAt: updatedAt ?? this.updatedAt,
    version: version,
    canSeePresence: canSeePresence,
    canWrite: canWrite,
    isListed: isListed ?? this.isListed,
    isPinned: isPinned ?? this.isPinned,
    isMuted: isMuted ?? this.isMuted,
    isArchived: isArchived ?? this.isArchived,
    unreadCount: unreadCount ?? this.unreadCount,
    lastReadSeq: lastReadSeq ?? this.lastReadSeq,
    clearedSeq: clearedSeq ?? this.clearedSeq,
    peerDeliveredSeq: peerDeliveredSeq,
    peerReadSeq: peerReadSeq,
    lastMessage: lastMessage == null ? this.lastMessage : lastMessage(),
  );
}
