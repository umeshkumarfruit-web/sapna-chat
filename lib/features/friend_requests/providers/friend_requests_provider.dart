import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/contact_model.dart';
import '../../contacts/controllers/contacts_controller.dart';

List<ContactModel> _newestFirst(Ref ref, ContactStatus status) {
  final contacts = ref.watch(contactsProvider).value ?? const <ContactModel>[];
  final oldest = DateTime.fromMillisecondsSinceEpoch(0);
  return contacts.where((c) => c.status == status).toList()
    ..sort((a, b) => (b.since ?? oldest).compareTo(a.since ?? oldest));
}

/// Requests waiting for my answer, newest first.
final incomingRequestsProvider = Provider<List<ContactModel>>(
  (ref) => _newestFirst(ref, ContactStatus.requestReceived),
);

/// Requests I sent that nobody answered yet, newest first.
final sentRequestsProvider = Provider<List<ContactModel>>(
  (ref) => _newestFirst(ref, ContactStatus.requestSent),
);

/// The number on the Contacts tab.
final pendingRequestsProvider = Provider<int>(
  (ref) => ref.watch(incomingRequestsProvider).length,
);
