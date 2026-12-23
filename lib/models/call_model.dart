import 'package:flutter/foundation.dart';

enum CallType { audio, video }

enum CallDirection { incoming, outgoing, missed }

@immutable
class CallModel {
  const CallModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.direction,
    required this.startedAt,
    this.duration = Duration.zero,
  });

  final String id;
  final String userId;
  final CallType type;
  final CallDirection direction;
  final DateTime startedAt;
  final Duration duration;
}
