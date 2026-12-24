import 'package:flutter/foundation.dart';

import 'user_model.dart';

enum CallType { audio, video }

enum CallDirection { incoming, outgoing, missed }

/// [missed] means that nobody answered: the caller gave up, or time did.
enum CallStatus { ringing, active, ended, missed, declined, busy }

/// Someone else in a call.
@immutable
class CallMember {
  const CallMember({
    required this.user,
    required this.status,
    required this.position,
    this.joinedAt,
  });

  factory CallMember.fromJson(Map<String, dynamic> json, UserModel user) =>
      CallMember(
        user: user,
        status: CallStatus.values.byName(json['status'] as String),
        position: (json['position'] as num).toInt(),
        joinedAt: json['joined_at'] as String?,
      );

  final UserModel user;
  final CallStatus status;

  /// Order of joining. The lower one of two starts their connection.
  final int position;

  /// As the server wrote it. It changes when someone leaves and comes back.
  final String? joinedAt;

  bool get isLive =>
      status == CallStatus.ringing || status == CallStatus.active;
}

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
    this.members = const [],
    this.position = 0,
    this.joinedAt,
  });

  factory CallModel.fromJson(
    Map<String, dynamic> json,
    UserModel peer, {
    List<CallMember> members = const [],
  }) {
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
      members: members,
      position: (json['position'] as num).toInt(),
      joinedAt: json['joined_at'] as String?,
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

  /// Everyone else who was asked to join.
  final List<CallMember> members;

  /// The own place and time of joining, as in [CallMember].
  final int position;
  final String? joinedAt;

  /// How many took part besides [peer].
  int get othersCount =>
      members.where((m) => m.joinedAt != null && m.user.id != peer.id).length;

  bool get isOver =>
      status != CallStatus.ringing && status != CallStatus.active;

  CallDirection get direction => isCaller
      ? CallDirection.outgoing
      : status == CallStatus.missed || status == CallStatus.busy
      ? CallDirection.missed
      : CallDirection.incoming;
}
