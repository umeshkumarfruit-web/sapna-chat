import 'package:flutter/foundation.dart';

enum MessageType { text, image, voice, document }

enum MessageStatus { sent, delivered, read }

@immutable
class MessageModel {
  const MessageModel({
    required this.id,
    required this.senderId,
    required this.sentAt,
    this.type = MessageType.text,
    this.text = '',
    this.status = MessageStatus.sent,
    this.replyToId,
    this.reactions = const {},
    this.isEdited = false,
    this.isDeleted = false,
    this.isForwarded = false,
    this.imageAsset,
    this.imageBytes,
    this.voiceLength = Duration.zero,
    this.fileName = '',
    this.fileInfo = '',
  });

  final String id;
  final String senderId;
  final DateTime sentAt;
  final MessageType type;

  /// The body of a text message, or the caption of an image.
  final String text;
  final MessageStatus status;
  final String? replyToId;

  /// User id to the emoji they reacted with.
  final Map<String, String> reactions;
  final bool isEdited;
  final bool isDeleted;
  final bool isForwarded;
  final String? imageAsset;
  final Uint8List? imageBytes;
  final Duration voiceLength;
  final String fileName;
  final String fileInfo;

  /// One line that describes the message in chat rows and reply previews.
  String get summary {
    if (isDeleted) return 'This message was deleted';
    return switch (type) {
      MessageType.text => text,
      MessageType.image => text.isEmpty ? 'Photo' : text,
      MessageType.voice => 'Voice message',
      MessageType.document => fileName,
    };
  }

  MessageModel copyWith({
    String? id,
    String? senderId,
    DateTime? sentAt,
    String? text,
    MessageStatus? status,
    Map<String, String>? reactions,
    bool? isEdited,
    bool? isDeleted,
    bool? isForwarded,
  }) => MessageModel(
    id: id ?? this.id,
    senderId: senderId ?? this.senderId,
    sentAt: sentAt ?? this.sentAt,
    type: type,
    text: text ?? this.text,
    status: status ?? this.status,
    replyToId: replyToId,
    reactions: reactions ?? this.reactions,
    isEdited: isEdited ?? this.isEdited,
    isDeleted: isDeleted ?? this.isDeleted,
    isForwarded: isForwarded ?? this.isForwarded,
    imageAsset: imageAsset,
    imageBytes: imageBytes,
    voiceLength: voiceLength,
    fileName: fileName,
    fileInfo: fileInfo,
  );

  /// A fresh copy for another chat, without replies or reactions.
  MessageModel forwarded({
    required String id,
    required String senderId,
    required DateTime sentAt,
  }) => MessageModel(
    id: id,
    senderId: senderId,
    sentAt: sentAt,
    type: type,
    text: text,
    isForwarded: true,
    imageAsset: imageAsset,
    imageBytes: imageBytes,
    voiceLength: voiceLength,
    fileName: fileName,
    fileInfo: fileInfo,
  );
}
