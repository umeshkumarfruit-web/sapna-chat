import 'package:flutter/foundation.dart';

import 'user_model.dart';

/// How someone is connected to the signed-in person.
enum ContactStatus {
  friend,
  requestReceived,
  requestSent,
  none,
  blocked;

  /// Reads the value that the database functions return.
  static ContactStatus parse(Object? value) => switch (value) {
    'friend' => friend,
    'request_received' => requestReceived,
    'request_sent' => requestSent,
    'blocked' => blocked,
    _ => none,
  };
}

@immutable
class ContactModel {
  const ContactModel({
    required this.user,
    required this.status,
    this.requestId,
    this.canSeePresence = false,
    this.since,
  });

  final UserModel user;
  final ContactStatus status;

  /// The open request, when there is one.
  final String? requestId;

  /// Whether this person lets us see if they are online.
  final bool canSeePresence;

  /// When the friendship, request or block began.
  final DateTime? since;

  bool get isPending =>
      status == ContactStatus.requestReceived ||
      status == ContactStatus.requestSent;

  ContactModel withStatus(
    ContactStatus status, {
    String? requestId,
    bool? canSeePresence,
  }) => ContactModel(
    user: user,
    status: status,
    requestId: requestId,
    canSeePresence: canSeePresence ?? this.canSeePresence,
    since: DateTime.now(),
  );

  /// Brings an older answer, such as a search result, up to date with the
  /// connections that Realtime keeps fresh.
  ContactModel updatedFrom(Map<String, ContactModel>? connections) {
    if (connections == null) return this;
    final now = connections[user.id];
    if (now?.status == status && now?.requestId == requestId) return this;
    if (now == null && status == ContactStatus.none) return this;
    return ContactModel(
      user: user,
      status: now?.status ?? ContactStatus.none,
      requestId: now?.requestId,
      canSeePresence: now?.canSeePresence ?? false,
      since: now?.since,
    );
  }
}
