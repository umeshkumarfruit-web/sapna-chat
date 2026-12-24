import 'package:flutter/foundation.dart';

import 'story_model.dart';

enum MessageType {
  text('text'),
  image('image'),
  video('video'),
  voice('audio'),
  document('document'),
  system('system');

  const MessageType(this.value);

  /// The name in the database.
  final String value;

  static MessageType parse(Object? value) => values.firstWhere(
    (type) => type.value == value,
    orElse: () => MessageType.system,
  );
}

/// How far a message of mine has come. The last three come from the server.
enum MessageStatus { sending, failed, sent, delivered, read }

/// When a message of mine reached the other person. Null: not yet, or not known.
@immutable
class MessageReceipt {
  const MessageReceipt({this.deliveredAt, this.readAt});

  factory MessageReceipt.fromJson(Map<String, dynamic> json) {
    DateTime? time(String key) => switch (json[key]) {
      final String text => DateTime.parse(text).toLocal(),
      _ => null,
    };
    return MessageReceipt(
      deliveredAt: time('delivered_at'),
      readAt: time('read_at'),
    );
  }

  final DateTime? deliveredAt;

  /// Also null when either person has read receipts off.
  final DateTime? readAt;
}

/// The file of a message. [bytes] exists only on the device that sends it.
@immutable
class MessageMedia {
  const MessageMedia({
    required this.path,
    required this.mimeType,
    required this.sizeBytes,
    required this.fileName,
    this.width,
    this.height,
    this.duration,
    this.waveform = const [],
    this.bytes,
  });

  factory MessageMedia.fromJson(Map<String, dynamic> json) => MessageMedia(
    path: json['path'] as String,
    mimeType: json['mime_type'] as String,
    sizeBytes: (json['size_bytes'] as num).toInt(),
    fileName: json['file_name'] as String,
    width: json['width'] as int?,
    height: json['height'] as int?,
    duration: switch (json['duration_ms']) {
      final int ms => Duration(milliseconds: ms),
      _ => null,
    },
    waveform: [
      for (final bar in json['waveform'] as List<dynamic>? ?? const [])
        (bar as num).toInt(),
    ],
  );

  /// Empty until the file is uploaded.
  final String path;
  final String mimeType;
  final int sizeBytes;
  final String fileName;
  final int? width;
  final int? height;
  final Duration? duration;

  /// Loudness from 0 to 100, for voice notes.
  final List<int> waveform;
  final Uint8List? bytes;

  double? get aspectRatio {
    final w = width, h = height;
    return w == null || h == null ? null : w / h;
  }

  String get extension => fileName.contains('.')
      ? fileName.split('.').last.toLowerCase()
      : mimeType.split('/').last;

  /// PDF · 1.4 MB
  String get info {
    final size = sizeBytes < 1024 * 1024
        ? '${(sizeBytes / 1024).ceil()} KB'
        : '${(sizeBytes / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${extension.toUpperCase()} · $size';
  }
}

String _summary(MessageType type, String text, String? fileName) =>
    switch (type) {
      MessageType.text => text,
      MessageType.image => text.isEmpty ? 'Photo' : text,
      MessageType.video => text.isEmpty ? 'Video' : text,
      MessageType.voice => 'Voice message',
      MessageType.document => fileName ?? 'Document',
      MessageType.system => 'This message needs a newer version of the app',
    };

/// The message that another one answers, as much of it as a quote shows.
@immutable
class ReplyPreview {
  const ReplyPreview({
    required this.id,
    this.senderId = '',
    this.type = MessageType.text,
    this.text = '',
    this.fileName,
    this.isAvailable = true,
  });

  ReplyPreview.of(MessageModel message)
    : id = message.id,
      senderId = message.senderId,
      type = message.type,
      text = message.text,
      fileName = message.media?.fileName,
      isAvailable = !message.isDeleted;

  factory ReplyPreview.fromJson(Map<String, dynamic> json) => ReplyPreview(
    id: json['id'] as String,
    senderId: json['sender_id'] as String? ?? '',
    type: MessageType.parse(json['type'] ?? 'text'),
    text: json['content'] as String? ?? '',
    fileName: json['file_name'] as String?,
    isAvailable: json['unavailable'] != true,
  );

  final String id;
  final String senderId;
  final MessageType type;
  final String text;
  final String? fileName;

  /// False when the original was deleted.
  final bool isAvailable;

  String get summary => isAvailable
      ? _summary(type, text, fileName)
      : 'This message is no longer available';
}

@immutable
class MessageModel {
  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.sentAt,
    this.type = MessageType.text,
    this.text = '',
    this.seq = 0,
    this.version = 0,
    this.media,
    this.reply,
    this.storyReply,
    this.reactions = const {},
    this.isEdited = false,
    this.isDeleted = false,
    this.isForwarded = false,
    this.hasFailed = false,
    this.failure,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) => MessageModel(
    id: json['id'] as String,
    conversationId: json['conversation_id'] as String,
    senderId: json['sender_id'] as String,
    sentAt: DateTime.parse(json['created_at'] as String).toLocal(),
    type: MessageType.parse(json['type']),
    text: json['content'] as String? ?? '',
    seq: (json['seq'] as num).toInt(),
    version: (json['version'] as num).toInt(),
    media: switch (json['media']) {
      final Map<String, dynamic> media => MessageMedia.fromJson(media),
      _ => null,
    },
    reply: switch (json['reply']) {
      final Map<String, dynamic> reply => ReplyPreview.fromJson(reply),
      _ => null,
    },
    storyReply: switch (json['story']) {
      {'id': _} && final Map<String, dynamic> story => StoryQuote(
        StoryModel.fromJson(story),
      ),
      Map<String, dynamic>() => const StoryQuote(null),
      _ => null,
    },
    reactions: {
      for (final r in json['reactions'] as List<dynamic>? ?? const [])
        (r as Map<String, dynamic>)['user_id'] as String: r['emoji'] as String,
    },
    isEdited: json['edited_at'] != null,
    isDeleted: json['deleted'] == true,
    isForwarded: json['forwarded'] == true,
  );

  /// Made on the device that writes the message, so a retry is harmless.
  final String id;
  final String conversationId;
  final String senderId;
  final DateTime sentAt;
  final MessageType type;

  /// The body of a text message, or the caption of a photo or video.
  final String text;

  /// The place in the conversation. Zero until the server has the message.
  final int seq;

  /// The conversation's change number when this message last changed.
  final int version;
  final MessageMedia? media;
  final ReplyPreview? reply;

  /// Set when the message answers a story.
  final StoryQuote? storyReply;

  /// User id to the emoji they reacted with.
  final Map<String, String> reactions;
  final bool isEdited;
  final bool isDeleted;
  final bool isForwarded;

  /// Sending stopped. [failure] says why.
  final bool hasFailed;
  final String? failure;

  bool get isSaved => seq > 0;

  /// One line that describes the message in chat rows and previews.
  String get summary => isDeleted
      ? 'This message was deleted'
      : _summary(type, text, media?.fileName);

  static const Duration editLimit = Duration(minutes: 15);
  static const Duration deleteLimit = Duration(hours: 24);

  bool get canEdit =>
      isSaved &&
      !isDeleted &&
      !isForwarded &&
      type != MessageType.voice &&
      type != MessageType.system &&
      DateTime.now().difference(sentAt) < editLimit;

  bool get canDeleteForEveryone =>
      isSaved && !isDeleted && DateTime.now().difference(sentAt) < deleteLimit;

  MessageModel copyWith({
    String? text,
    Map<String, String>? reactions,
    bool? isEdited,
    bool? isDeleted,
    bool? hasFailed,
    String? failure,
  }) => MessageModel(
    id: id,
    conversationId: conversationId,
    senderId: senderId,
    sentAt: sentAt,
    type: type,
    text: text ?? this.text,
    seq: seq,
    version: version,
    media: media,
    reply: reply,
    storyReply: storyReply,
    reactions: reactions ?? this.reactions,
    isEdited: isEdited ?? this.isEdited,
    isDeleted: isDeleted ?? this.isDeleted,
    isForwarded: isForwarded,
    hasFailed: hasFailed ?? this.hasFailed,
    failure: failure,
  );
}
