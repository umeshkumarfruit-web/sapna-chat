import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/contact_model.dart';
import '../../../providers/app_providers.dart';

final contactsProvider =
    AsyncNotifierProvider<ContactsController, List<ContactModel>>(
      ContactsController.new,
    );

final pendingRequestsProvider = Provider<int>(
  (ref) => (ref.watch(contactsProvider).value ?? const <ContactModel>[])
      .where((c) => c.status == ContactStatus.requestReceived)
      .length,
);

/// Contacts in memory. Requests change locally and reach nobody.
class ContactsController extends AsyncNotifier<List<ContactModel>> {
  @override
  Future<List<ContactModel>> build() =>
      ref.watch(contactRepositoryProvider).fetchContacts();

  void _set(String userId, ContactStatus status) {
    final contacts = state.value;
    if (contacts == null) return;
    state = AsyncData([
      for (final c in contacts) c.user.id == userId ? c.withStatus(status) : c,
    ]);
  }

  void sendRequest(String id) => _set(id, ContactStatus.requestSent);
  void cancelRequest(String id) => _set(id, ContactStatus.none);
  void accept(String id) => _set(id, ContactStatus.friend);
  void reject(String id) => _set(id, ContactStatus.none);
}
