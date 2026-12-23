import 'package:flutter/foundation.dart';

import 'user_model.dart';

enum CallType { audio, video }

enum CallDirection { incoming, outgoing, missed }

/// [missed] means that nobody answered: the caller gave up, or time did.
enum CallStatus { ringing, active, ended, missed, declined, busy }

@immutable
class CallModel {
  const CallModel({
    required this.id,
    required this.peer,
    required this.type,
    required this.isCaller,
    required this.status,
    required this.startedAt,
    this.duration = Duration.zero,
    this.canCall = true,
  });

  factory CallModel.fromJson(Map<String, dynamic> json, UserModel peer) {
    DateTime? time(String key) =>
        DateTime.tryParse(json[key] as String? ?? '')?.toLocal();
    final answered = time('answered_at');
    final ended = time('ended_at');
    return CallModel(
      id: json['id'] as String,
      peer: peer,
      type: CallType.values.byName(json['type'] as String),
      isCaller: json['is_caller'] == true,
      status: CallStatus.values.byName(json['status'] as String),
      startedAt: time('created_at')!,
      duration: answered == null || ended == null
          ? Duration.zero
          : ended.difference(answered),
      canCall: json['can_call'] == true,
    );
  }

  final String id;
  final UserModel peer;
  final CallType type;

  /// Whether the signed-in person placed it.
  final bool isCaller;
  final CallStatus status;
  final DateTime startedAt;
  final Duration duration;

  /// Whether the two are still friends.
  final bool canCall;

  bool get isOver =>
      status != CallStatus.ringing && status != CallStatus.active;

  CallDirection get direction => isCaller
      ? CallDirection.outgoing
      : status == CallStatus.missed || status == CallStatus.busy
      ? CallDirection.missed
      : CallDirection.incoming;
}
