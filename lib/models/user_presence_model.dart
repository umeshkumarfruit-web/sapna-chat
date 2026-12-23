import 'package:flutter/foundation.dart';

/// This device's live connection.
enum ConnectionStatus { offline, connecting, online }

/// Someone's presence. [isOnline] comes only from a live connection.
@immutable
class UserPresenceModel {
  const UserPresenceModel({
    required this.userId,
    this.isOnline = false,
    this.lastSeenAt,
  });

  final String userId;
  final bool isOnline;
  final DateTime? lastSeenAt;
}
