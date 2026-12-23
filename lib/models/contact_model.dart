import 'package:flutter/foundation.dart';

import 'user_model.dart';

enum ContactStatus { friend, requestReceived, requestSent, none }

@immutable
class ContactModel {
  const ContactModel({required this.user, required this.status});

  final UserModel user;
  final ContactStatus status;

  ContactModel withStatus(ContactStatus status) =>
      ContactModel(user: user, status: status);
}
